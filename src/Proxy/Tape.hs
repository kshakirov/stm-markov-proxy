module Proxy.Tape
  ( writeParserStatus
  , readParserStatus
  , writeHttpMethod
  , readHttpMethod
  , writeTapeInt
  , readTapeInt
  , tapeIntSize
  , methodDataSize
  , uriDataSize
  , recognizingDataSize
  , parserStateSize
  , writeMethodData
  , readMethodData
  , writeUriData
  , readUriData
  , writeRecognizingData
  , readRecognizingData
  , writeParserState
  , readParserState
  , writeRequestStreamAutomatonStatus
  , readRequestStreamAutomatonStatus
  ) where

import Control.Monad (unless)
import Data.Bits ((.|.), shiftL, shiftR)
import qualified Data.ByteString as B
import qualified Data.ByteString.Internal as BI
import Data.Int (Int64)
import Data.Primitive.ByteArray
  ( MutableByteArray, getSizeofMutableByteArray, readByteArray, writeByteArray )
import Data.Word (Word8, Word64)
import Foreign.Storable (pokeByteOff)
import GHC.Exts (RealWorld)
import Proxy.Encoding
  ( decodeParserStatus, encodeParserStatus, decodeHttpMethod, encodeHttpMethod
  , encodeRequestStreamAutomatonStatus, decodeRequestStreamAutomatonStatus )
import Proxy.Types
  ( ParserStatus, HttpMethod, MethodData(..), UriData(..)
  , RecognizingData(..), ParserState(..), RequestStreamAutomatonStatus )

-- Every offset is in bytes; no alignment is required. This initial layout uses
-- one byte per enum and eight little-endian bytes per signed Int.
-- Records follow declaration order, recursively:
--   MethodData:      guess | matchingIndex
--   UriData:         actual byte count | buffer bytes | maxLength | bufferLength
--   RecognizingData: method | uriData | httpVersion
--   ParserState:     currentState | currentIndex | recognizingData
-- The byte-count prefix makes a variable-length ByteString self-delimiting.
-- Size functions report storage needed for this value, not reserved capacity.
-- A growing value must be rewritten into a sufficiently large caller-owned slot;
-- fields after its ByteString move when the actual byte count changes.
tapeIntSize :: Int
tapeIntSize = 8

methodDataSize :: Int
methodDataSize = 1 + tapeIntSize

uriDataSize :: UriData -> Int
uriDataSize value = 3 * tapeIntSize + B.length (buffer value)

recognizingDataSize :: RecognizingData -> Int
recognizingDataSize value = methodDataSize + uriDataSize (uriData value) + tapeIntSize

parserStateSize :: ParserState -> Int
parserStateSize value = 1 + tapeIntSize + recognizingDataSize (recognizingData value)

fits :: MutableByteArray RealWorld -> Int -> Int -> IO Bool
fits tape offset size = do
  capacity <- getSizeofMutableByteArray tape
  pure (offset >= 0 && size >= 0 && offset <= capacity && size <= capacity - offset)

requireSpace :: MutableByteArray RealWorld -> Int -> Int -> IO ()
requireSpace tape offset size = do
  enough <- fits tape offset size
  unless enough $ ioError (userError "Proxy.Tape: range outside tape")

writeParserStatus :: MutableByteArray RealWorld -> Int -> ParserStatus -> IO ()
writeParserStatus tape offset status = do
  requireSpace tape offset 1
  writeByteArray tape offset (encodeParserStatus status)

readParserStatus :: MutableByteArray RealWorld -> Int -> IO (Maybe ParserStatus)
readParserStatus tape offset = do
  enough <- fits tape offset 1
  if not enough then pure Nothing else do
    code <- readByteArray tape offset
    pure (decodeParserStatus code)

writeHttpMethod :: MutableByteArray RealWorld -> Int -> HttpMethod -> IO ()
writeHttpMethod tape offset value = do
  requireSpace tape offset 1
  writeByteArray tape offset (encodeHttpMethod value)

readHttpMethod :: MutableByteArray RealWorld -> Int -> IO (Maybe HttpMethod)
readHttpMethod tape offset = do
  enough <- fits tape offset 1
  if not enough then pure Nothing else do
    code <- readByteArray tape offset
    pure (decodeHttpMethod code)

writeTapeInt :: MutableByteArray RealWorld -> Int -> Int -> IO ()
writeTapeInt tape offset value = do
  requireSpace tape offset tapeIntSize
  let bits = fromIntegral value :: Word64
      go i
        | i == tapeIntSize = pure ()
        | otherwise = do
            writeByteArray tape (offset + i) (fromIntegral (bits `shiftR` (8 * i)) :: Word8)
            go (i + 1)
  go 0

-- Nothing means truncated storage or a value outside this platform's Int range.
readTapeInt :: MutableByteArray RealWorld -> Int -> IO (Maybe Int)
readTapeInt tape offset = do
  enough <- fits tape offset tapeIntSize
  if not enough then pure Nothing else do
    let go i bits
          | i == tapeIntSize = pure bits
          | otherwise = do
              byte <- readByteArray tape (offset + i) :: IO Word8
              go (i + 1) (bits .|. (fromIntegral byte `shiftL` (8 * i)))
    bits <- go 0 (0 :: Word64)
    let signed = toInteger (fromIntegral bits :: Int64)
    pure $ if signed < toInteger (minBound :: Int) || signed > toInteger (maxBound :: Int)
      then Nothing else Just (fromInteger signed)

writeMethodData :: MutableByteArray RealWorld -> Int -> MethodData -> IO ()
writeMethodData tape offset value = do
  requireSpace tape offset methodDataSize
  writeHttpMethod tape offset (guess value)
  writeTapeInt tape (offset + 1) (matchingIndex value)

readMethodData :: MutableByteArray RealWorld -> Int -> IO (Maybe MethodData)
readMethodData tape offset = do
  enough <- fits tape offset methodDataSize
  if not enough then pure Nothing else do
    methodValue <- readHttpMethod tape offset
    indexValue <- readTapeInt tape (offset + 1)
    pure (MethodData <$> methodValue <*> indexValue)

writeUriData :: MutableByteArray RealWorld -> Int -> UriData -> IO ()
writeUriData tape offset value = do
  requireSpace tape offset (uriDataSize value)
  let bytes = buffer value
      count = B.length bytes
      bufferStart = offset + tapeIntSize
      go i
        | i == count = pure ()
        | otherwise = do
            writeByteArray tape (bufferStart + i) (B.index bytes i)
            go (i + 1)
  writeTapeInt tape offset count
  go 0
  writeTapeInt tape (bufferStart + count) (maxLength value)
  writeTapeInt tape (bufferStart + count + tapeIntSize) (bufferLength value)

readUriData :: MutableByteArray RealWorld -> Int -> IO (Maybe UriData)
readUriData tape offset = do
  enough <- fits tape offset (3 * tapeIntSize)
  if not enough then pure Nothing else do
    countValue <- readTapeInt tape offset
    capacity <- getSizeofMutableByteArray tape
    case countValue of
      Just count | count >= 0 && count <= capacity - offset - 3 * tapeIntSize -> do
        let bufferStart = offset + tapeIntSize
        -- Allocate only the ByteString required by the reconstructed record.
        bytes <- BI.create count $ \pointer -> do
          let go i
                | i == count = pure ()
                | otherwise = do
                    byte <- readByteArray tape (bufferStart + i) :: IO Word8
                    pokeByteOff pointer i byte
                    go (i + 1)
          go 0
        maxValue <- readTapeInt tape (bufferStart + count)
        lengthValue <- readTapeInt tape (bufferStart + count + tapeIntSize)
        pure (UriData bytes <$> maxValue <*> lengthValue)
      _ -> pure Nothing

writeRecognizingData :: MutableByteArray RealWorld -> Int -> RecognizingData -> IO ()
writeRecognizingData tape offset value = do
  requireSpace tape offset (recognizingDataSize value)
  let uriStart = offset + methodDataSize
  writeMethodData tape offset (method value)
  writeUriData tape uriStart (uriData value)
  writeTapeInt tape (uriStart + uriDataSize (uriData value)) (httpVersion value)

readRecognizingData :: MutableByteArray RealWorld -> Int -> IO (Maybe RecognizingData)
readRecognizingData tape offset = do
  enough <- fits tape offset (methodDataSize + 4 * tapeIntSize)
  if not enough then pure Nothing else do
    methodValue <- readMethodData tape offset
    uriValue <- readUriData tape (offset + methodDataSize)
    case uriValue of
      Nothing -> pure Nothing
      Just uri -> do
        versionValue <- readTapeInt tape (offset + methodDataSize + uriDataSize uri)
        pure (RecognizingData <$> methodValue <*> pure uri <*> versionValue)

writeParserState :: MutableByteArray RealWorld -> Int -> ParserState -> IO ()
writeParserState tape offset value = do
  requireSpace tape offset (parserStateSize value)
  writeParserStatus tape offset (currentState value)
  writeTapeInt tape (offset + 1) (currentIndex value)
  writeRecognizingData tape (offset + 1 + tapeIntSize) (recognizingData value)

-- The caller chooses a byte outside the ParserState region.
writeRequestStreamAutomatonStatus :: MutableByteArray RealWorld -> Int -> RequestStreamAutomatonStatus -> IO ()
writeRequestStreamAutomatonStatus tape offset status = do
  requireSpace tape offset 1
  writeByteArray tape offset (encodeRequestStreamAutomatonStatus status)

readRequestStreamAutomatonStatus :: MutableByteArray RealWorld -> Int -> IO (Maybe RequestStreamAutomatonStatus)
readRequestStreamAutomatonStatus tape offset = do
  enough <- fits tape offset 1
  if not enough then pure Nothing else do
    code <- readByteArray tape offset
    pure (decodeRequestStreamAutomatonStatus code)

readParserState :: MutableByteArray RealWorld -> Int -> IO (Maybe ParserState)
readParserState tape offset = do
  enough <- fits tape offset (2 + 6 * tapeIntSize)
  if not enough then pure Nothing else do
    statusValue <- readParserStatus tape offset
    indexValue <- readTapeInt tape (offset + 1)
    recognizedValue <- readRecognizingData tape (offset + 1 + tapeIntSize)
    pure (ParserState <$> statusValue <*> indexValue <*> recognizedValue)

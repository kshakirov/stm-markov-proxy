{-# LANGUAGE OverloadedStrings #-}
module Proxy.RSR where

-- import qualified Data.ByteString as B
-- import qualified Data.ByteString.Internal as BI
-- import Data.Int (Int64)
import Data.Primitive.ByteArray
 ( MutableByteArray, getSizeofMutableByteArray, readByteArray, writeByteArray, newByteArray )
import Data.Word (Word64)
import GHC.Exts (RealWorld)
import Data.Bits

testRSR :: IO ()
testRSR = putStrLn "Hello RSR"


--data RSR = RSR { buffer :: MutableByteArray RealWorld, counter :: Int, heldMask :: Word64}


newtype Operation = Operation  Word64

o_read, o_replace :: Operation
o_read = Operation 1
o_replace = Operation 2

newtype Stage = Stage Word64
  deriving (Eq)

s_complete, s_incomplete, s_error :: Stage
s_complete = Stage 1
s_incomplete = Stage 2
s_error = Stage 3

data RsrCassette  =RsrCassette { cmponentId :: Word64,  dataLength :: Word64 , dataOffset :: Word64 , operation :: Operation, targetOffset :: Word64, targetLength:: Word64, stage :: Stage }

data RSR = RSR {count :: Int, buffer :: MutableByteArray RealWorld, holdMask :: Word64}


fromWord64 :: Word64 -> Operation
fromWord64 = Operation

toWord64 :: Operation -> Word64
toWord64 (Operation w )= w

stageFromWord64 :: Word64 -> Stage
stageFromWord64  =  Stage

stageToWord64 ::   Stage -> Word64
stageToWord64 (Stage w)  =   w

createRSR :: Int -> IO RSR
createRSR bufSize =do 
  buf <- newByteArray (bufSize * 56)
  return RSR{count =0 ,buffer  = buf , holdMask=0}



readFromRsr :: RSR ->IO RsrCassette
readFromRsr stack  = do
  readCassetteAt stack (count stack - 1)

readCassetteAt :: RSR -> Int -> IO RsrCassette
readCassetteAt stack index = do
  let offset = index * 7
  componentId <- readByteArray (buffer stack) offset :: IO Word64
  dataLength <-  readByteArray (buffer stack) (offset + 1) :: IO Word64
  dataOffset <-  readByteArray (buffer stack) (offset + 2) :: IO Word64
  operation <-  readByteArray (buffer stack) (offset + 3) :: IO Word64
  targetOffset <-  readByteArray (buffer stack) (offset + 4) :: IO Word64
  targetLength <-  readByteArray (buffer stack) (offset + 5) :: IO Word64
  stage <-  readByteArray (buffer stack) (offset + 6) :: IO Word64
  return RsrCassette {cmponentId = componentId,
                      dataLength = dataLength,
                      dataOffset=dataOffset,
                      operation=fromWord64 operation,
                      targetOffset =targetOffset,
                      targetLength =targetLength,
                      stage =stageFromWord64 stage }

readFromRsrLastByComponentId :: RSR -> Word64 -> IO (Maybe RsrCassette)
readFromRsrLastByComponentId stack wantedId = search (count stack - 1)
  where
    search index
      | index < 0 = pure Nothing
      | otherwise = do
          cassette <- readCassetteAt stack index
          if cmponentId cassette == wantedId
            then pure (Just cassette)
            else search (index - 1)

writeToRsr :: RSR -> RsrCassette -> IO RSR
writeToRsr stack cassete  = do
  let offset = count stack * 7
  writeByteArray (buffer stack)  offset (cmponentId cassete)
  writeByteArray (buffer stack)  (offset + 1) (dataLength cassete)
  writeByteArray (buffer stack)  (offset + 2) (dataOffset cassete)
  writeByteArray (buffer stack)  (offset + 3) $ toWord64 (operation cassete)
  writeByteArray (buffer stack)  (offset + 4) (targetOffset cassete)
  writeByteArray (buffer stack)  (offset + 5) (targetLength cassete)
  writeByteArray (buffer stack)  (offset + 6) $ stageToWord64 (stage cassete)
  
  return stack {count = count stack + 1}

  

getRSRCount :: RSR -> Int
getRSRCount rsr = (count) rsr


clearRSR :: RSR -> RSR
clearRSR rsr = RSR{buffer = (buffer ) rsr, count = 0, holdMask = (holdMask) rsr}

clearRSRHold :: RSR -> RSR
clearRSRHold rsr = rsr {holdMask = 0}


isRSRHeld :: RSR -> Bool
isRSRHeld rsr = (holdMask) rsr > 0

setRSRHeld :: RSR -> Int -> RSR
setRSRHeld rsr componentId = rsr {holdMask= (holdMask) rsr .|. fromIntegral componentId}



resolveRanges :: RSR -> Int -> ([(Word64, Word64)], [(Word64, Word64, Word64, Word64)]) -> IO ([(Word64, Word64)], [(Word64, Word64, Word64, Word64)])
resolveRanges rsr left (rd, rp)
  | left >= count rsr = pure (rd, rp)
  | otherwise = do
      cassette <- readCassetteAt rsr left
      case operation cassette of
        Operation 1
          | dataLength cassette > 0 ->
              resolveRanges rsr (left + 1)
                (rd ++ [(dataOffset cassette, dataLength cassette)], rp)
        Operation 2 ->
          resolveRanges rsr (left + 1)
            (rd, rp ++ [(dataLength cassette, dataOffset cassette,
                         targetLength cassette, targetOffset cassette)])
        _ -> resolveRanges rsr (left + 1) (rd, rp)

resolveSendRanges :: [(Word64, Word64)] -> [(Word64, Word64, Word64, Word64)] -> [(Word64, Word64)]
resolveSendRanges reads replaces = reverse (goReads reads markedReplaces [])
  where
    markedReplaces = [(sourceOffset, sourceLength, targetOffset, targetLength, False)
                     | (sourceLength, sourceOffset, targetLength, targetOffset) <- replaces]

    goReads [] _ result = result
    goReads ((readOffset, readLength):rest) pending result =
      let (nextReplaces, nextResult) =
            goRange readOffset (readOffset + readLength) pending result
      in goReads rest nextReplaces nextResult

    goRange start end [] result =
      ([], prependRange start (end - start) result)
    goRange start end pending@((sourceOffset, sourceLength, targetOffset, targetLength, targetAdded):rest) result
      | sourceEnd <= start =
          goRange start end rest result
      | sourceOffset >= end =
          (pending, prependRange start (end - start) result)
      | otherwise =
          let withPrefix = if start < sourceOffset
                             then prependRange start (sourceOffset - start) result
                             else result
              withTarget = if targetAdded
                             then withPrefix
                             else prependRange targetOffset targetLength withPrefix
              afterReplacement = max start sourceEnd
          in if sourceEnd >= end
               then ((sourceOffset, sourceLength, targetOffset, targetLength, True) : rest, withTarget)
               else goRange afterReplacement end rest withTarget
      where
        sourceEnd = sourceOffset + sourceLength

    prependRange _ 0 result = result
    prependRange offset len result = (offset, len) : result

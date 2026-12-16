{-# LANGUAGE OverloadedStrings #-}
module Proxy.RSR where

-- import qualified Data.ByteString as B
-- import qualified Data.ByteString.Internal as BI
-- import Data.Int (Int64)
import Data.Primitive.ByteArray
 ( MutableByteArray, getSizeofMutableByteArray, readByteArray, writeByteArray )
import Data.Word (Word64)
import GHC.Exts (RealWorld)

testRSR :: IO ()
testRSR = putStrLn "Hello RSR"


newtype Operation = Operation  Word64

o_read, o_replace :: Operation
o_read = Operation 1
o_replace = Operation 2

newtype Stage = Stage Word64

s_complete, s_incomplete, s_error :: Stage
s_complete = Stage 1
s_incomplete = Stage 2
s_error = Stage 3

data RsrCassette  =RsrCassette { cmponentId :: Word64,  dataLength :: Word64 , dataOffset :: Word64 , operation :: Operation, targetOffset :: Word64, targetLength:: Word64, stage :: Stage }

data RsrStack = RsrStack {count :: Int, buffer :: MutableByteArray RealWorld, holdMask :: Word64}


fromWord64 :: Word64 -> Operation
fromWord64 = Operation

stageFromWord64 :: Word64 -> Stage
stageFromWord64  =  Stage


readFromRsr :: RsrStack -> Int -> IO RsrCassette
readFromRsr stack count = do
  let offset = count * 7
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
  
  



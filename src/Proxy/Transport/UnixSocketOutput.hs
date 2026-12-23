{-# LANGUAGE OverloadedStrings #-}
module Proxy.Transport.UnixSocketOutput
  ( connectUnixSocket
  , sendUnixChunk
  ,unixSocketOutput,
unixSocketRead,
   unixSocekWrite,
   closeUnixSocket
  ) where

import Control.Exception (onException)
import qualified Data.ByteString as B
import qualified Data.ByteString.Char8 as BC
import Network.Socket (Socket)
import qualified Network.Socket as S
import qualified Network.Socket.ByteString as SB
import Proxy.Transport.TcpInput (TcpState(..))

import qualified Proxy.RSR as R (RSR(..),createRSR, readFromRsr, readFromRsrLastByComponentId, writeToRsr, resolveRanges, resolveSendRanges, RsrCassette(..), Operation(..), Stage(..),stageFromWord64, stageToWord64, toWord64,fromWord64, o_read, s_incomplete, s_complete, s_error, o_replace)






connectUnixSocket :: FilePath -> IO Socket
connectUnixSocket socketPath = do
  output <- S.socket S.AF_UNIX S.Stream S.defaultProtocol
  S.connect output (S.SockAddrUnix socketPath) `onException` S.close output
  pure output

sendUnixChunk :: Socket -> B.ByteString -> IO ()
sendUnixChunk = SB.sendAll


unixSocekWrite:: TcpState -> IO (Either B.ByteString TcpState)
unixSocekWrite state  = do
  let stack = rsr state

  if R.holdMask stack >  0
    then  return (Right state)
    else do
      (reads, replaces) <- R.resolveRanges stack 0 ([], [])
      let ranges = R.resolveSendRanges reads replaces
          chunks = map (\(offset, len) ->
            B.take (fromIntegral len) (B.drop (fromIntegral offset) (payload state))) ranges
      putStrLn "RSR bytes to Unix backend:"
      BC.putStr (B.concat chunks)
      putStrLn ""
      mapM_ (SB.sendAll (unixSocket state)) chunks
      return (Right state )
  

unixSocketOutput :: FilePath -> B.ByteString -> IO()
unixSocketOutput filePath chunk = do
  f_sock <- connectUnixSocket filePath
  sendUnixChunk f_sock chunk

unixSocketRead :: TcpState -> IO (Either B.ByteString TcpState)
unixSocketRead state = do
  chunk <- SB.recv (unixSocket state) 1023
  if (B.length chunk)  > 0 
    then return ( Right state {payload=chunk})
    else return (Left "all read")

closeUnixSocket :: TcpState -> IO ()
closeUnixSocket s =
  S.close (unixSocket s)

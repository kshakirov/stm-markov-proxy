{-# LANGUAGE ForeignFunctionInterface #-}
{-# LANGUAGE OverloadedStrings #-}
module Main where

import Foreign.Marshal.Alloc (alloca)
import Foreign.Storable (peek)
import Foreign.Ptr (Ptr)
import Foreign.C.Types (CInt(..))
import Foreign.C.Types (CChar(..), CLong(..))
import Foreign.Ptr (Ptr, WordPtr(..))
import Foreign.C.String (withCString, CString)
import Foreign.Marshal.Array (withArray)
import System.Directory (getCurrentDirectory)
import qualified Data.ByteString as B
foreign import ccall unsafe "ruby_init_stack"
  rubyInitStack :: Ptr () -> IO ()

foreign import ccall unsafe "ruby_init"
  rubyInit :: IO ()

foreign import ccall unsafe "ruby_cleanup"
  rubyCleanup :: CInt -> IO CInt

foreign import ccall "rb_str_new"
  rbStrNew :: Ptr CChar -> CLong -> IO WordPtr

foreign import ccall safe "rb_load_protect"
  rbLoadProtect :: WordPtr -> CInt -> Ptr CInt -> IO ()


foreign import ccall "rb_intern"
  rbIntern :: CString -> IO WordPtr

foreign import ccall "rb_eval_string"
  rbEvalString :: CString -> IO WordPtr

foreign import ccall "rb_funcallv"
  rbFuncallv :: WordPtr -> WordPtr -> CInt
             -> Ptr WordPtr -> IO WordPtr

main :: IO ()
main = alloca $ \stackBoundary -> do
  rubyInitStack stackBoundary
  rubyInit
  currentDirectory <- getCurrentDirectory
  let fileName = currentDirectory ++ "/app/handle_request.rb"
  fileValue <- withCString fileName $ \path ->
    rbStrNew path (fromIntegral (length fileName))

  alloca $ \loadState -> do
    rbLoadProtect fileValue 0 loadState
    status <- peek loadState
    if status /= 0
      then putStrLn ("Ruby rb_load failed, state: " ++ show status)
      else do
        receiver <- withCString "self" rbEvalString
        methodId <- withCString "handle_request" rbIntern
        rubyString <- B.useAsCStringLen "bytes" $ \(ptr, len) ->
          rbStrNew ptr (fromIntegral len)
        putStrLn "Ruby file loaded; calling handle_request"
        _ <- withArray [rubyString] $ \args ->
          rbFuncallv receiver methodId 1 args
        pure ()
  status <- rubyCleanup 0
  putStrLn ("Ruby MRI cleanup status: " ++ show status)

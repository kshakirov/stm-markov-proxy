{-# LANGUAGE ForeignFunctionInterface #-}

module Main where

import Foreign.Marshal.Alloc (alloca)
import Foreign.Ptr (Ptr)
import Foreign.C.Types (CInt(..))

foreign import ccall unsafe "ruby_init_stack"
  rubyInitStack :: Ptr () -> IO ()

foreign import ccall unsafe "ruby_init"
  rubyInit :: IO ()

foreign import ccall unsafe "ruby_cleanup"
  rubyCleanup :: CInt -> IO CInt

main :: IO ()
main = alloca $ \stackBoundary -> do
  rubyInitStack stackBoundary
  rubyInit
  putStrLn "Ruby MRI initialized from Haskell"
  status <- rubyCleanup 0
  putStrLn ("Ruby MRI cleanup status: " ++ show status)

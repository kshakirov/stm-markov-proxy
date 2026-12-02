module Proxy.Encoding
  ( encodeParserStatus
  , decodeParserStatus
  , encodeHttpMethod
  , decodeHttpMethod
  , encodeRequestStreamAutomatonStatus
  , decodeRequestStreamAutomatonStatus
  ) where

import Data.Word (Word8)
import Proxy.Types (ParserStatus(..), HttpMethod(..), RequestStreamAutomatonStatus(..))

-- Explicit byte codes for the automaton tape, independent of GHC's layout.
encodeParserStatus :: ParserStatus -> Word8
encodeParserStatus Method          = 0
encodeParserStatus URI             = 1
encodeParserStatus Version         = 2
encodeParserStatus Error           = 3
encodeParserStatus Success         = 4
encodeParserStatus Finish          = 5
encodeParserStatus ExpectCLRF      = 6
encodeParserStatus HeaderName      = 7
encodeParserStatus HeaderValue     = 8
encodeParserStatus ExpectFinalCLRF = 9

decodeParserStatus :: Word8 -> Maybe ParserStatus
decodeParserStatus 0 = Just Method
decodeParserStatus 1 = Just URI
decodeParserStatus 2 = Just Version
decodeParserStatus 3 = Just Error
decodeParserStatus 4 = Just Success
decodeParserStatus 5 = Just Finish
decodeParserStatus 6 = Just ExpectCLRF
decodeParserStatus 7 = Just HeaderName
decodeParserStatus 8 = Just HeaderValue
decodeParserStatus 9 = Just ExpectFinalCLRF
decodeParserStatus _ = Nothing

encodeHttpMethod :: HttpMethod -> Word8
encodeHttpMethod PUT    = 0
encodeHttpMethod GET    = 1
encodeHttpMethod POST   = 2
encodeHttpMethod PATCH  = 3
encodeHttpMethod HEAD   = 4
encodeHttpMethod DELETE = 5
encodeHttpMethod PSTAR  = 6

decodeHttpMethod :: Word8 -> Maybe HttpMethod
decodeHttpMethod 0 = Just PUT
decodeHttpMethod 1 = Just GET
decodeHttpMethod 2 = Just POST
decodeHttpMethod 3 = Just PATCH
decodeHttpMethod 4 = Just HEAD
decodeHttpMethod 5 = Just DELETE
decodeHttpMethod 6 = Just PSTAR
decodeHttpMethod _ = Nothing

encodeRequestStreamAutomatonStatus :: RequestStreamAutomatonStatus -> Word8
encodeRequestStreamAutomatonStatus RSA_Finished      = 0
encodeRequestStreamAutomatonStatus RSA_NeedsMoreData = 1
encodeRequestStreamAutomatonStatus RSA_Error         = 2

decodeRequestStreamAutomatonStatus :: Word8 -> Maybe RequestStreamAutomatonStatus
decodeRequestStreamAutomatonStatus 0 = Just RSA_Finished
decodeRequestStreamAutomatonStatus 1 = Just RSA_NeedsMoreData
decodeRequestStreamAutomatonStatus 2 = Just RSA_Error
decodeRequestStreamAutomatonStatus _ = Nothing

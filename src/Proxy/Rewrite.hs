{-# LANGUAGE OverloadedStrings #-}
module Proxy.Rewrite where

import qualified Data.ByteString as B
import Data.Bits
import Data.Primitive.ByteArray
import Data.Word
import Proxy.Types
import Proxy.Markov
import Proxy.Wirth
import Proxy.Transport.TcpInput (TcpState (payload , tape,rsr))
import Proxy.Tape(writeParserState, readParserState, writeParserStatus, writeRequestStreamAutomatonStatus, parserStateSize, readRequestStreamAutomatonStatus)
import qualified Proxy.RSR as R (RSR(..),createRSR, readFromRsr, readFromRsrLastByComponentId, writeToRsr, RsrCassette(..), Operation(..), Stage(..),stageFromWord64, stageToWord64, toWord64,fromWord64, o_read, s_incomplete, s_complete, s_error, o_replace)

extractURI ::   ParserState -> Maybe B.ByteString
extractURI  parserState = case currentState parserState of
  Success -> 
    Just  (buffer (uriData (recognizingData parserState)))
  Error  -> Nothing
  _ -> Nothing

methodLength :: HttpMethod -> Word64
methodLength method = case method of
  GET    -> 3
  PUT    -> 3
  POST   -> 4
  PATCH  -> 5
  HEAD   -> 4
  DELETE -> 6
  PSTAR  -> 1



-- extractAll:: B.ByteString -> ParserState -> Maybe [Int]
-- extractAll s parserState = case (currentState parserState) of
--   Success ->
--     let rIndexList = reverse (parsed parserState)
--     in Just rIndexList
--   _ -> Nothing


requestStreamAutomaton :: B.ByteString -> B.ByteString -> ParserState->  (RequestStreamAutomatonStatus , ParserState, B.ByteString)
requestStreamAutomaton body fragment  ws_in =
    let  n_body = B.concat [body, fragment] 
         ws_out =  runWirth ws_in  fragment
         in
      case (currentState ws_out) of
        Success -> (RSA_Finished, ws_out,n_body)
        Error -> (RSA_Error,ws_out, n_body)
        _-> (RSA_NeedsMoreData, ws_out,n_body)
      
requestStreamAutomatonComponent:: TcpState -> IO(Either B.ByteString TcpState)
requestStreamAutomatonComponent s= do
  let stack = rsr s
  maybe_input <- R.readFromRsrLastByComponentId stack 1
  case maybe_input of
    Nothing -> pure (Right s)
    Just input -> do
      let fragment = B.take (fromIntegral (R.dataLength input))
                   (B.drop (fromIntegral (R.dataOffset input)) (payload s))
      maybe_parser_state <- readParserState (tape s) 0
      case maybe_parser_state of
        Just parserState
          | currentState parserState == Success -> pure (Right s)
        _ -> do
          let initialParserState =
                let uriState = UriData{buffer="",bufferLength=0,maxLength=2048}
                in ParserState{currentState=Method,currentIndex=0,
                     recognizingData=RecognizingData{uriData=uriState,
                       method=MethodData{guess=PSTAR,matchingIndex=0},httpVersion=0}}
              parser_state = maybe initialParserState id maybe_parser_state
              (status, wirthState, _) = requestStreamAutomaton B.empty fragment parser_state
          writeParserState (tape s) 0 wirthState
          writeRequestStreamAutomatonStatus (tape s) (parserStateSize wirthState) status
          saved <- readParserState (tape s) 0
          print saved
          case status of
            RSA_Finished -> do
              rsr_new <- R.writeToRsr stack R.RsrCassette
                { R.cmponentId = 2
                , R.dataLength = 0
                , R.dataOffset = 0
                , R.operation = R.o_read
                , R.targetOffset = 0
                , R.targetLength = 0
                , R.stage = R.s_complete
                }
              let rsr_new_new = rsr_new {R.holdMask=R.holdMask rsr_new .&. complement 2}
              pure (Right s {rsr=rsr_new_new})
            RSA_Error -> do
              rsr_new <- R.writeToRsr stack R.RsrCassette
                { R.cmponentId = 2
                , R.dataLength = 0
                , R.dataOffset = 0
                , R.operation = R.o_read
                , R.targetOffset = 0
                , R.targetLength = 0
                , R.stage = R.s_error
                }
              let rsr_new_new = rsr_new {R.holdMask=R.holdMask rsr_new .&. complement 2}
              pure (Right s {rsr=rsr_new_new})
            _ -> do
              rsr_new <- R.writeToRsr stack R.RsrCassette
                { R.cmponentId = 2
                , R.dataLength = 0
                , R.dataOffset = 0
                , R.operation = R.o_read
                , R.targetOffset = 0
                , R.targetLength = 0
                , R.stage = R.s_incomplete
                }
              let rsr_new_new = rsr_new {R.holdMask=R.holdMask rsr_new .|. 2}
              pure (Right s {rsr=rsr_new_new})
  
      
    
requestRewrite :: RewriteType ->    ParserState -> [(B.ByteString, B.ByteString)] -> B.ByteString
requestRewrite RewriteUrl  parserState rules =
  let ms = extractURI parserState in 
    case ms of
      Just uri -> runMarkov rules uri
      Nothing -> "no uri"

requestRewrite RewriteMethod  pareserState rules = 
  case   guess (method (recognizingData pareserState)) of
  GET -> "GET"
  POST -> "POST"
  PUT -> "PUT"
  _ -> ""


requestRewrite RewriteHeader  pareserState rules =
  " Via: 1.1 stm-markov-proxy\r\n\r\n"

requestRewriteComponent :: TcpState -> IO (Either B.ByteString TcpState)
requestRewriteComponent s = do
    let stack = rsr s
    maybe_markov <- R.readFromRsrLastByComponentId stack 4
    case maybe_markov of
      Just _ -> return (Right s)
      _ -> do
        maybe_input <- R.readFromRsrLastByComponentId stack 2
        case maybe_input of
          Just cassette
            | R.stage cassette == R.s_incomplete -> return (Right s)
          _ -> do
            maybe_parser_state <- readParserState (tape s) 0
            case maybe_parser_state of
              Just parser_state -> do
                maybe_automaton_status <- readRequestStreamAutomatonStatus
                  (tape s) (parserStateSize parser_state)
                case maybe_automaton_status of
                  Just RSA_Finished -> do
                    let r = requestRewrite RewriteUrl parser_state [("v1","BB")]
                    print r
                    let rd = recognizingData parser_state
                        uri = buffer (uriData rd)
                        httpMethod = guess (method rd)
                    rsr_new <- R.writeToRsr stack R.RsrCassette
                      { R.cmponentId = 4
                      , R.dataLength = fromIntegral  (B.length uri)  -- this one just for the time being
                      , R.dataOffset = methodLength httpMethod + 1 -- get plus space
                      , R.operation = R.o_replace
                      , R.targetOffset = fromIntegral (B.length (payload s))
                      , R.targetLength = fromIntegral (B.length r)
                      , R.stage = R.s_complete
                      }
                    return (Right s {rsr = rsr_new, payload = B.concat [payload s, r]})
                  _ -> return (Right s)
              Nothing -> return (Right s)


testMutArray :: IO()
testMutArray = do
  arr <- newByteArray 128
  len <- getSizeofMutableByteArray arr
  print len 



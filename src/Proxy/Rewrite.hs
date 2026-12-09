{-# LANGUAGE OverloadedStrings #-}
module Proxy.Rewrite where

import qualified Data.ByteString as B
import Data.Primitive.ByteArray
import Data.Word
import Proxy.Types
import Proxy.Markov
import Proxy.Wirth
import Proxy.Transport.TcpInput (TcpState (payload , tape))
import Proxy.Tape(writeParserState, readParserState, writeParserStatus, writeRequestStreamAutomatonStatus, parserStateSize, readRequestStreamAutomatonStatus)


extractURI ::   ParserState -> Maybe B.ByteString
extractURI  parserState = case currentState parserState of
  Success -> 
    Just  (buffer (uriData (recognizingData parserState)))
  Error  -> Nothing
  _ -> Nothing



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
  maybe_parser_state <- readParserState (tape s ) 0

  case maybe_parser_state of
    Just parser_state ->
      do 
       let (status, wirthState, acc_requestBuffer)  = requestStreamAutomaton (payload s) (payload s ) parser_state
       writeParserState (tape s) 0 wirthState
       writeRequestStreamAutomatonStatus (tape s) (parserStateSize wirthState) status
       saved <- readParserState (tape s) 0
       print saved
       return (Right s)
          
    Nothing -> do
      
        let uriState = UriData{buffer="",bufferLength=0,maxLength=2048} 
          
        let parser_state  =  ParserState{currentState = Method, currentIndex =0, 
                                     recognizingData =RecognizingData{uriData=uriState, method = MethodData{guess = PSTAR, matchingIndex=0},httpVersion=0}}
                             
        let (status, wirthState, acc_requestBuffer)  = requestStreamAutomaton (payload s) (payload s ) parser_state
        writeParserState (tape s) 0 wirthState
        writeRequestStreamAutomatonStatus (tape s) (parserStateSize wirthState) status
        saved <- readParserState (tape s) 0
        print saved
        return (Right s )
  
      
    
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
requestRewriteComponent s =do 
    maybe_automaton_status <- readRequestStreamAutomatonStatus (tape s ) 0
    case maybe_automaton_status of
      Just status->
        case status of
          RSA_Finished -> do
            maybe_parser_state <- readParserState (tape s ) 0
            case maybe_parser_state of
              Just parser_state -> do
                let r = requestRewrite RewriteUrl parser_state [("v1","BB")]
                print(r)
                return (Right s)
              _ ->            return (Right s)

          _-> return (Right s)
      Nothing -> return (Right s)


testMutArray :: IO()
testMutArray = do
  arr <- newByteArray 128
  len <- getSizeofMutableByteArray arr
  print len 



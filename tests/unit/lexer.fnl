(local {: lex} (require :src.lexer))
(local file "sample.lua")

(fn check-positions [source expected]
  (local tokens (lex source file))
  (assert (= (length expected) (length tokens)))
  (each [i [kind text line col] (ipairs expected)]
    (local t (. tokens i))
    (assert (and (= t.kind kind) (= t.text text) (= t.file file)
                 (= t.line line) (= t.col col))
            (string.format "unexpected token %d: %s %q at %d:%d" i t.kind
                           t.text t.line t.col))))

(fn check-list [kind words]
  (local tokens (lex words file))
  (var i 1)
  (each [word (string.gmatch words "%S+")]
    (local t (. tokens i))
    (assert (and (= kind t.kind) (= word t.text)) word)
    (set i (+ i 1)))
  (assert (and (= (length tokens) i) (= (. tokens i :kind) :eof))))

(fn test []
  (check-positions "" [[:eof "" 1 1]])
  (check-list :keyword
              "and break do else elseif end false for function goto if in local nil not or repeat return then true until while")
  (check-list :name "global global2 local_x _1 Global")
  (check-list :symbol
              "+ - * / // % ^ # & | ~ << >> == ~= <= >= < > = ( ) { } [ ] :: ; : , . .. ...")
  (check-list :number "42 .5 1. 3.14 0e+2 1.E-9 0xF 0X0.8 0x.ap4 0Xff.P-2")
  (check-positions "--[==[x\r\ny]=]z]==]local--[=not-long\n\r a='x\\\"'\r--end"
                   [[:keyword "local" 2 10]
                    [:name "a" 3 2]
                    [:symbol "=" 3 3]
                    [:string "'x\\\"'" 3 4]
                    [:eof "" 4 6]])
  (local long "[=[\n ]] --x \r]=]")
  (local short "\"a\\z \r\n b\\\nc\"")
  (check-positions (.. long short "x")
                   [[:string long 1 1]
                    [:string short 3 4]
                    [:name "x" 5 3]
                    [:eof "" 5 4]])
  (check-positions (.. (string.char 239 187 191) "#!/usr/bin/lua\nx")
                   [[:name "x" 2 1] [:eof "" 2 2]])
  (each [_ [bad col message] (ipairs [["@" 2 "unexpected character"]
                                      ["[=x" 2 "invalid long string delimiter"]
                                      ["[==[x]=]" 2 "unfinished long string"]
                                      ["--[[x" 4 "unfinished long comment"]
                                      ["'a\\" 2 "unfinished string"]
                                      ["'a\nb'" 2 "unfinished string"]
                                      ["'\\256'"
                                       3
                                       "decimal escape exceeds 255"]
                                      ["1e-" 2 "malformed number"]
                                      ["0xp1" 2 "malformed number"]
                                      ["1..2" 2 "malformed number"]
                                      ["1abc" 2 "malformed number"]])]
    (local (ok err) (pcall lex (.. "\n " bad) file))
    (local prefix (string.format "%s:2:%d: error: %s" file col message))
    (assert (and (not ok) (= prefix (string.sub err 1 (length prefix)))) bad)))

test

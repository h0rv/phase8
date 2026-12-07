(each [_ name (ipairs [:lexer
                       :parser
                       :literals
                       :transform
                       :scopes
                       :bundler
                       :cartsource
                       :picolex
                       :picorewrite])]
  ((require (.. "tests.unit." name)))
  (print (.. "ok: " name)))

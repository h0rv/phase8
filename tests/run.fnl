(each [_ name (ipairs [:lexer
                       :parser
                       :literals
                       :transform
                       :scopes
                       :bundler
                       :callbacks
                       :cartsource
                       :picolex
                       :picorewrite])]
  ((require (.. "tests.unit." name)))
  (print (.. "ok: " name)))

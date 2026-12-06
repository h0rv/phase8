(each [_ name (ipairs [:lexer :parser :literals :transform :scopes :bundler])]
  ((require (.. "tests.unit." name)))
  (print (.. "ok: " name)))

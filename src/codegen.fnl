;; Keep source line breaks. Separate tokens when joining them could change
;; how the target lexer reads them (notably - -, . ., and [ [).
(fn needs-space [left right]
  (let [a (left:sub -1)
        b (right:sub 1 1)]
    (or (and (a:match "[%w_]") (b:match "[%w_]"))
        (and (a:match "[%d.]") (= b ".")) (and (= a ".") (b:match "%d"))
        (and (= a "-") (= b "-")) (and (= a "[") (b:match "[%[=]"))
        (and (a:match "[<>=~/^:+*%%&|\\%-]") (b:match "[<>=~/^:+*%%&|\\%-]")))))

(fn emit [tokens ?keep-spacing]
  (local parts [])
  (var prev nil)
  (each [_ tok (ipairs tokens)]
    (when (and (not= tok.kind :eof) (not= tok.text ""))
      (if (and prev (> tok.line prev.end_line))
          (table.insert parts (.. "\n" (string.rep " " (- tok.col 1))))
          (and prev (or (and ?keep-spacing (> tok.col prev.end_col))
                        (needs-space prev.text tok.text)))
          (table.insert parts " "))
      (table.insert parts tok.text)
      (set prev tok)))
  (table.concat parts))

{: emit}

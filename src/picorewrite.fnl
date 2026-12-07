(local {: parse} (require :src.parser))

;; Edit individual tokens, never the text between AST nodes: it can contain
;; comments, blank lines or unrelated statements. Nested nodes arrive first.
(fn rewrite [source tokens edits]
  (local (_ nodes) (parse tokens true))
  (local spellings [])
  (local occupied {})
  (each [i t (ipairs tokens)]
    (tset occupied t.text true)
    (local next-token (. tokens (+ i 1)))
    (tset spellings i (if (and (= t.kind :number) (= (t.text:sub 1 1) "-"))
                          ;; The sign is part of the Pico literal, including before ^.
                          ;; Before a new parenthesized statement don't introduce a call.
                          (if (and next-token (= next-token.text "("))
                              (.. " " t.text)
                              (.. "(" t.text ")"))
                          ;; PICO-8 allows 1then or 2end in minified source. Lua does not.
                          (and (= t.kind :number) next-token
                               (= next-token.start (+ t.stop 1))
                               (next-token.text:match "^[%a_]"))
                          (.. t.text " ")
                          t.text)))

  (fn temp [role]
    (var n (.. "__p8_" role))
    (while (. occupied n) (set n (.. n "_")))
    n)

  (local base (temp :base))
  (local key (temp :key))

  (fn prepend [i text]
    (tset spellings i (.. text (. spellings i))))

  (fn append [i text]
    (tset spellings i (.. (. spellings i) text)))

  (fn compound [s]
    (local lhs s.lhs)
    (local simple (= lhs.tag :name))
    (local slot (if simple lhs.name
                    (= lhs.tag :field) (.. base "." lhs.name)
                    (.. base "[" key "]")))
    (when (not simple)
      (prepend lhs.first (.. " do local " base "="))
      (local sep (+ lhs.base.last 1))
      (if (= lhs.tag :field)
          (tset spellings sep (.. "; " base "."))
          (do
            (tset spellings sep (.. "; local " key "="))
            (tset spellings lhs.last (.. "; " slot)))))
    (tset spellings s.operator (.. " = " slot " " s.op " ("))
    (append s.last (if simple ");" ") end;")))

  (each [_ s (ipairs nodes)]
    (local t (. tokens s.first))
    (local last (. tokens s.last))
    (when (> (or last.end_line last.line) t.line)
      (error (string.format "%s:%d:%d: error: shorthand must occupy one line"
                            t.file t.line t.col) 0))
    (case s.tag
      :compound (compound s)
      :shortprint (do
                    (tset spellings s.first " print(")
                    (append s.last ");"))
      :then-keyword (tset spellings s.first "then")
      :if (do
            (append (. s.branches 1 :cond :last) " then ")
            (append s.last " end;"))
      :while (do
               (append s.cond.last " do ")
               (append s.last " end;"))))
  (local changes [])
  (each [_ e (ipairs edits)]
    ;; x-//comment must not become x---comment (which loses the minus).
    (local text (if (and (> e.first 1)
                         (= (source:sub (- e.first 1) (- e.first 1)) "-")
                         (= (e.text:sub 1 2) "--"))
                    (.. " " e.text)
                    e.text))
    (table.insert changes {:first e.first :last e.last : text}))
  (each [i t (ipairs tokens)]
    (local text (. spellings i))
    (when (not= (source:sub t.start t.stop) text)
      (table.insert changes {:first t.start :last t.stop : text})))
  (table.sort changes (fn [a b] (< a.first b.first)))
  (local out [])
  (var pos 1)
  (each [_ e (ipairs changes)]
    (table.insert out (source:sub pos (- e.first 1)))
    (table.insert out e.text)
    (set pos (+ e.last 1)))
  (table.insert out (source:sub pos))
  (table.concat out))

{: rewrite}

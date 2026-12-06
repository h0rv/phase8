;; Larger binding powers bind more tightly. Unary operators sit below ^.
(local power {"or" 1
              "and" 2
              "<" 3
              ">" 3
              "<=" 3
              ">=" 3
              "~=" 3
              "==" 3
              "|" 4
              "~" 5
              "&" 6
              "<<" 7
              ">>" 7
              ".." 8
              "+" 9
              "-" 9
              "*" 10
              "/" 10
              "//" 10
              "%" 10
              "^" 12})

(local unary {"not" true "-" true "#" true "~" true})
(local terminator {"end" true "until" true "else" true "elseif" true})

(fn parse [tokens]
  (var i 1)
  (var loops 0)
  (var allow-dots true) ; the main chunk is variadic

  (fn peek [?ahead]
    (. tokens (math.min (+ i (or ?ahead 0)) (length tokens))))

  (fn text [] (. (peek) :text))

  (fn fail [msg ?idx]
    (local t (. tokens (or ?idx i)))
    (error (string.format "%s:%d:%d: error: %s" t.file t.line t.col msg) 0))

  (fn take []
    (let [s (text)] (set i (+ i 1)) s))

  (fn eat [s]
    (when (= (text) s) (take)))

  (fn need [s]
    (or (eat s) (fail (.. "expected '" s "'"))))

  (fn node [tag first fields]
    (set fields.tag tag)
    (set fields.first first)
    (set fields.last (- i 1))
    fields)

  ;; global and goto were ordinary names before 5.5 and 5.2 respectively.

  (fn identifier? [t] (or (= t.kind :name) (= t.text :global) (= t.text :goto)))

  (fn ident []
    (if (identifier? (peek)) (take) (fail "expected identifier")))

  (fn name []
    (local first i)
    (node :name first {:name (ident)}))

  (fn comma-list [read-one]
    (local xs [(read-one)])
    (while (eat ",") (table.insert xs (read-one)))
    xs)

  (var expr nil)
  (var block nil)

  (fn exprs [] (comma-list expr))

  (fn func [first]
    (need "(")
    (local params [])
    (var vararg false)
    (var varname nil)
    (when (not= (text) ")")
      (var more true)
      (while more
        (if (eat "...")
            (do
              (set vararg true)
              (when (identifier? (peek)) (set varname (name)))
              (set more false))
            (do
              (table.insert params (name))
              (set more (eat ","))))))
    (need ")")
    (local old-loops loops)
    (local old-dots allow-dots)
    (set loops 0)
    (set allow-dots vararg)
    (local body (block))
    (need :end)
    (set loops old-loops)
    (set allow-dots old-dots)
    (node :function first {: params : body : vararg : varname}))

  (fn constructor []
    (local first i)
    (need "{")
    (local entries [])
    (while (not= (text) "}")
      (local pos i)
      (local entry (if (eat "[")
                       (let [key (expr)]
                         (need "]")
                         (need "=")
                         (node :keyitem pos {: key :value (expr)}))
                       (and (identifier? (peek)) (= (. (peek 1) :text) "="))
                       (let [n (ident)]
                         (need "=")
                         (node :nameditem pos {:name n :value (expr)}))
                       (node :item pos {:value (expr)})))
      (table.insert entries entry)
      (when (not (or (eat ",") (eat ";") (= (text) "}")))
        (fail "expected ',' or '}'")))
    (need "}")
    (node :table first {: entries}))

  (fn string-lit []
    (local pos i)
    (node :string pos {:value (take)}))

  (fn args []
    (if (eat "(") (let [xs (if (= (text) ")") [] (exprs))]
                    (need ")")
                    xs)
        (= (text) "{") [(constructor)]
        (= (. (peek) :kind) :string) [(string-lit)]
        (fail "expected call arguments")))

  (fn prefix []
    (local first i)
    (var e (if (eat "(")
               (let [inner (expr)] (need ")") (node :paren first {:expr inner}))
               (name)))
    (var more true)
    (while more
      (if (eat ".") (set e (node :field first {:base e :name (ident)}))
          (eat "[")
          (let [key (expr)]
            (need "]")
            (set e (node :index first {:base e : key}))) (eat ":")
          (let [method (ident)
                xs (args)]
            (set e (node :call first {:callee e : method :args xs})))
          (or (= (text) "(") (= (text) "{") (= (. (peek) :kind) :string))
          (set e (node :call first {:callee e :args (args)})) (set more false)))
    e)

  (fn primary []
    (local pos i)
    (local t (peek))
    (if (= t.kind :number) (node :number pos {:value (take)})
        (= t.kind :string) (string-lit) (= t.text :nil)
        (node :nil pos {:value (take)}) (or (= t.text :true) (= t.text :false))
        (node :boolean pos {:value (take)}) (eat "...")
        (do
          (when (not allow-dots)
            (fail "cannot use '...' outside a vararg function" pos))
          (node :vararg pos {})) (eat :function) (func pos)
        (= t.text "{") (constructor) (or (= t.text "(") (identifier? t))
        (prefix) (fail "expected expression")))

  (set expr (fn [?minimum]
              (local first i)
              (var left (if (. unary (text))
                            (let [op (take)
                                  right (expr 11)]
                              (node :unary first {: op :operator first : right}))
                            (primary)))
              (while (>= (or (. power (text)) 0) (or ?minimum 1))
                (local operator i)
                (local op (take))
                (local p (. power op))
                (local right (expr (if (or (= op "..") (= op "^")) p (+ p 1))))
                (set left (node :binary first {: op : operator : left : right})))
              left))

  (fn attr []
    (when (eat "<")
      (local pos i)
      (local a (ident))
      (when (not (or (= a :close) (= a :const)))
        (fail (.. "unknown attribute '" a "'") pos))
      (need ">")
      a))

  (fn decl-name []
    (let [n (name)] (set n.attr (attr)) (set n.last (- i 1)) n))

  (fn funcstmt [first ?scope]
    (local pos i)
    (need :function)
    (var target (name))
    (var method nil)
    (when (not ?scope)
      (while (eat ".")
        (set target (node :field target.first {:base target :name (ident)})))
      (when (eat ":") (set method (ident))))
    (local f (func pos))
    (node :funcstmt first {: target :func f : method :scope ?scope}))

  (fn declaration [first scope]
    (if (= (text) :function) (funcstmt first scope)
        (let [a (attr)
              star (and (= scope :global) (eat "*"))
              names (if star [] (comma-list decl-name))
              vals (if (and (not star) (eat "=")) (exprs) [])]
          (node scope first {: names
                             :values vals
                             :attr a
                             :star (when star
                                     true)}))))

  (fn loop-body []
    (set loops (+ loops 1))
    (let [body (block)] (set loops (- loops 1)) body))

  (fn forstmt [first]
    (local n (name))
    (if (eat "=")
        (let [start (expr)
              _ (need ",")
              stop (expr)
              step (when (eat ",") (expr))]
          (need :do)
          (local body (loop-body))
          (need :end)
          (node :fornum first {:name n : start : stop : step : body}))
        (let [names [n]]
          (while (eat ",") (table.insert names (name)))
          (need :in)
          (local vals (exprs))
          (need :do)
          (local body (loop-body))
          (need :end)
          (node :forin first {: names :values vals : body}))))

  (fn branch [] (local cond (expr)) (need :then) {: cond :body (block)})

  (fn ifstmt [first]
    (local branches [(branch)])
    (while (eat :elseif) (table.insert branches (branch)))
    (local otherwise (when (eat :else) (block)))
    (need :end)
    (node :if first {: branches : otherwise}))

  (fn target [e]
    (when (not (or (= e.tag :name) (= e.tag :field) (= e.tag :index)))
      (fail "invalid assignment target" e.first))
    e)

  (fn assign-or-call [first]
    (local e (prefix))
    (if (and (= e.tag :call) (not= (text) ",") (not= (text) "="))
        (node :callstmt first {:expr e})
        (let [targets [(target e)]]
          (while (eat ",")
            (table.insert targets (target (prefix))))
          (need "=")
          (node :assign first {: targets :values (exprs)}))))

  (fn done? []
    (or (= (. (peek) :kind) :eof) (. terminator (text))))

  (fn statement []
    (local first i)
    (if (eat :local) (declaration first :local)
        (and (= (text) :global)
             (let [t (peek 1)]
               (or (identifier? t) (= t.text "*") (= t.text "<")
                   (= t.text :function))))
        (do
          (take)
          (declaration first :global)) (= (text) :function)
        (funcstmt first) (eat :if) (ifstmt first) (eat :for) (forstmt first)
        (eat :do) (let [body (block)] (need :end) (node :do first {: body}))
        (eat :while) (let [cond (expr)] (need :do) (local body (loop-body))
                      (need :end)
                      (node :while first {: cond : body}))
        (eat :repeat)
        (let [body (loop-body)]
          (need :until)
          (node :repeat first {: body :cond (expr)})) (eat :return)
        (node :return first
              {:values (if (or (done?) (= (text) ";")) [] (exprs))})
        (eat :break) (do
                      (when (= loops 0) (fail "break outside loop" first))
                      (node :break first {})) (eat "::")
        (let [n (ident)] (need "::") (node :label first {:name n}))
        (and (= (text) :goto) (identifier? (peek 1)))
        (do
          (take)
          (node :goto first {:name (ident)})) (assign-or-call first)))

  (set block (fn []
               (local stmts [])
               (while (not (done?))
                 (when (not (eat ";"))
                   (let [s (statement)]
                     (table.insert stmts s)
                     (when (= s.tag :return)
                       (eat ";")
                       (when (not (done?))
                         (fail "return must be the last statement in a block"
                               s.first))))))
               stmts))
  (local stmts (block))
  (when (not= (. (peek) :kind) :eof)
    (fail "unexpected block terminator"))
  stmts)

{: parse}

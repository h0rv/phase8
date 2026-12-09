(local {: lex} (require :src.lexer))
(local {: parse} (require :src.parser))
(local {: transform : callbacks} (require :src.transform))
(local {: emit} (require :src.codegen))

(fn diagnostic [tok level msg]
  (string.format "%s:%d:%d: %s: %s" tok.file tok.line tok.col level msg))

(fn fail [tok msg] (error (diagnostic tok :error msg) 0))

(fn read-file [path]
  (let [f (io.open path :rb)]
    (when f
      (let [(data err) (f:read :a)]
        (f:close)
        (when (not data) (fail {:file path :line 1 :col 1} err))
        data))))

(fn entry-returns [block tokens warn root?]
  (each [i stmt (ipairs block)]
    (if (= stmt.tag :return)
        (let [tok (. tokens stmt.first)]
          (when (not (and root? (= i (length block))))
            (fail tok "non-trailing return in entry chunk"))
          ;; Frontends often end the entry with `return _draw`. Dropping a
          ;; name or literal needs no warning, but dropping a call may matter.
          (when (accumulate [effect false _ v (ipairs stmt.values)]
                  (or effect
                      (not (or (= v.tag :name) (= v.tag :nil) (= v.tag :number)
                               (= v.tag :string) (= v.tag :boolean)
                               (= v.tag :function)))))
            (warn tok
                  "the cartridge ignores this final return; its expression will not run"))
          (for [j stmt.first stmt.last] (set (. tokens j :text) ""))
          (table.remove block i))
        (do
          (when stmt.body (entry-returns stmt.body tokens warn false))
          (each [_ branch (ipairs (or stmt.branches []))]
            (entry-returns branch.body tokens warn false))
          (when stmt.otherwise (entry-returns stmt.otherwise tokens warn false))))))

(local keywords {})
(each [word (string.gmatch "and break do else elseif end false for function goto if in local nil not or repeat return then true until while"
                           "%S+")]
  (tset keywords word true))

;; A module is itself a variadic Lua chunk. Nested functions own their own dots.
(fn uses-chunk-dots? [node]
  (if (not= (type node) :table) false
      (or (= node.tag :function) (= node.tag :funcstmt)) false
      (= node.tag :vararg) true
      (do
        (var found false)
        (each [_ v (pairs node) &until found] (set found (uses-chunk-dots? v)))
        found)))

(fn concat-shim [name]
  (.. "local function " name "(t, sep, i, j)\n"
      "  local s = ''\n  i = i or 1\n  for k = i, j or #t do\n"
      "    if k > i then s = s .. (sep or '') end\n    s = s .. t[k]\n  end\n  return s\nend"))

(fn compile [entry opts]
  (local roots [(or (entry:match "^(.*)/[^/]*$") ".")])
  (each [_ path (ipairs (or opts.paths []))]
    (table.insert roots path))
  (local sources {})
  (local reserved {}) ; user spellings across all discovered chunks
  (local exact {}) ; keep existing lowercase names, especially globals such as print
  ;; Reserve the cart API even when no literal use appears in the input:
  ;; compiler rewrites and PICO-8 itself use these names independently.
  (each [word (string.gmatch "abs add all assert atan2 band bnot bor btn btnp bxor camera cartdata ceil chr circ circfill clip cls cocreate color coresume cos costatus count cstore cursor del deli dget dir dset extcmd fget fillp flip flr foreach fset getmetatable inext ipairs line load ls lshr map mapdraw max memcpy memset menuitem mget mid min mset music next ord oval ovalfill pack pairs pal palt peek peek2 peek4 pget poke poke2 poke4 print printh pset rawequal rawget rawlen rawset rect rectfill reload reset rnd rotl rotr rrect rrectfill run select serial setmetatable sfx sget sgn shl shr sin split spr sqrt srand sset sspr stat stop sub t time tline tonum tostr trace type unpack yield"
                             "%S+")]
    (tset exact word true))
  (each [name (pairs callbacks)] (tset exact name true))
  (local function-origin {:file entry :line 1 :col 1})

  (fn source [path]
    (when (= nil (. sources path))
      (tset sources path (or (read-file path) false)))
    (. sources path))

  (fn resolve [name tok]
    (when (name:find "%c")
      (fail tok "invalid control character in module name"))
    (let [stem (name:gsub "%." "/")]
      (var found nil)
      (each [_ root (ipairs roots) &until found]
        (each [_ tail (ipairs [".lua" "/init.lua"]) &until found]
          (let [path (.. root "/" stem tail)]
            (when (source path) (set found path)))))
      (or found (fail tok (.. "module not found: " name)))))

  (when (not (source entry)) (fail function-origin "cannot read entry file"))
  ;; A later module may use a name already allocated for an earlier wrapper.
  ;; Replay with all known spellings reserved rather than capturing that name.
  (var retry true)
  ;; A quoted lookup can precede the module that defines its named field.
  (local members
         (when opts.lowercase
           (setmetatable {}
                         {:__newindex (fn [t k v]
                                        (rawset t k v)
                                        (set retry true))})))
  (var output nil)
  (var diagnostics nil)
  (while retry
    (set retry false)
    (local warnings [])
    (local chunks [])
    (local active {})
    (local modules {})
    (local names {})
    (local used {})
    (local generated {})

    (fn allocate [base helper? ?original]
      (var id base)
      (var n 1)
      (while (or (. used id) (. keywords id) (and helper? (. reserved id))
                 (and (. exact id) (not= id ?original)))
        (set n (+ n 1))
        (set id (.. base "_" n)))
      (tset used id (or ?original true))
      (when helper? (tset generated id true))
      id)

    (fn fresh [base]
      (allocate (if opts.lowercase (base:lower) base) true))

    (fn rename [name]
      (if (and (not opts.lowercase) (not (. keywords name))) name
          (or (. names name) (let [id (allocate (name:lower) false name)]
                               (tset names name id)
                               id))))

    (var concat? false)
    (local concat-name (fresh :_p8_concat))

    (fn warn [tok msg] (table.insert warnings (diagnostic tok :warning msg)))

    (fn visit [path entry?]
      (tset active path true)
      (let [tokens (lex (source path) path)
            block (parse tokens)]
        (each [_ tok (ipairs tokens)]
          (when (= tok.kind :name)
            (let [id (if opts.lowercase (tok.text:lower) tok.text)]
              (when (. generated id) (set retry true))
              (tset reserved id true)
              (when (= tok.text id)
                (tset exact id true)
                (when (and (. used id) (not= (. used id) id))
                  (set retry true))))))

        (fn import [name tok]
          (let [dep (resolve name tok)]
            (when (. active dep) (fail tok (.. "circular import: " name)))
            (or (. modules dep) (let [id (fresh (.. "_m_"
                                                    (name:gsub "[^%w_]" "_")))
                                      (body dots?) (visit dep false)]
                                  (tset modules dep id)
                                  (table.insert chunks
                                                (.. "local " id " = (function("
                                                    (if dots? "..." "") ")\n"
                                                    body "\nend)("
                                                    (if dots?
                                                        (string.format "%q"
                                                                       name)
                                                        "")
                                                    ")"))
                                  id))))

        (transform block tokens
                   {:entry entry?
                    : warn
                    : fail
                    : rename
                    : fresh
                    : members
                    :shims opts.shims
                    :require_module (and (not opts.no_bundle) import)
                    :concat_name concat-name
                    :use_concat #(set concat? true)})
        (when entry? (entry-returns block tokens warn true))
        (tset active path nil)
        (values (emit tokens true) (and (not entry?) (uses-chunk-dots? block)))))

    (let [body (visit entry true)]
      (when concat? (table.insert chunks 1 (concat-shim concat-name)))
      ;; Newlines do not terminate calls in Lua: `end)()\n(f)()` is one call chain.
      (when (and (> (length chunks) 0) (body:match "^%s*%("))
        (table.insert chunks ";"))
      (table.insert chunks body)
      (set output (.. (table.concat chunks "\n") "\n"))
      (set diagnostics warnings)))
  (values output diagnostics))

{: compile}

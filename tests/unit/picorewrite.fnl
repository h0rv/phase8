(local {: lex} (require :src.picolex))
(local {: rewrite} (require :src.picorewrite))

(fn convert [src] (rewrite src (lex src "cart.p8" 17)))
(fn run [src env]
  (local out (convert src))
  (local (f err) (load out "=converted" :t env))
  (assert f (.. out "\n" (tostring err)))
  (f))

(fn reject [source line col]
  (local (ok err) (pcall convert source))
  (local prefix (string.format "cart.p8:%d:%d: error:" line col))
  (assert (and (not ok) (= prefix (err:sub 1 (length prefix))))
          (.. source ": " (tostring err))))

(fn test []
  (local plain
         "-- if (x) ?\r\n\tfunction _draw() print('!=') end  --[[ ? += ]]\n")
  (assert (= plain (convert plain)))
  (assert (= (run "local x=0; x += 1; return x" {}) 1))
  (assert (= (convert "a\t=0b11\\2^^b!=c //hey\r\n") "a\t=3//2~b~=c -- hey\r\n"))
  (assert (= (run "return 2-// a comment\n1" {}) 1))
  (assert (= (run "return 1-0xffff^2" {}) 0))
  (assert (= (run "local a=0xffff\n(function()a+=1 end)() return a" {}) 0))
  (assert (= (run "local x=3 x*=1+2 x-=9-2 x^=2^2 x\\=3 x%=4 x+=4 x>>=1 x<<=2 x|=1 x&=7 x^^=3 return x"
                  {}) 2))
  (assert (= (run "local x=16 x/=2*4 return x" {}) 2))
  (assert (= (run "local t,k={1,2},1 local old=t local function rhs() t={} k=2 return 9 end t[k]+=rhs() return old[1]"
                  {}) 10))
  (assert (= (run "local t={4} local k=0 t[(function()k+=1 return k end)()]*=3 return t[1]"
                  {}) 12))
  (assert (= (run "local s='a' s..='b'..'c' return s" {}) "abc"))
  ;; Do not duplicate the receiver/key or move the read past RHS effects.
  (local trace [])
  (local t
         (setmetatable {}
                       {:__index (fn [_ k] (table.insert trace (.. "read:" k))
                                   8)
                        :__newindex (fn [_ k v]
                                      (table.insert trace (.. "write:" k ":" v)))}))
  (local env {:root (fn [] (table.insert trace "root") [t])
              :idx (fn [] (table.insert trace "idx") 1)
              :key (fn [] (table.insert trace "key") "k")
              :rhs (fn [] (table.insert trace "rhs") 3)})
  (run (.. "local __p8_base,__p8_key,__p8_base_=7,2,1\n"
           "root()[idx()][key()] *= rhs()+__p8_base-__p8_key-__p8_base_\n"
           "root()[idx()]--[[keep]].x+=rhs()") env)
  (assert (= (table.concat trace "/")
             "root/idx/key/read:k/rhs/write:k:56/root/idx/read:x/rhs/write:x:11"))
  (assert (= (run (.. "local x=0 while(x<3)x+=1\n"
                      "if(x==3)x+=2 x*=3 else x=100\n"
                      "if(x==0)then x=0 elseif(x>1)do x+=2 else x=3 end\n"
                      "if x>0do if(x==17)x*=2 end return x")
                  {}) 34))
  (local lines [])
  (local console
         {:print (fn [...]
                   (table.insert lines (table.concat [...] ":")))})
  (run (.. "local x=1 if(x) while(x<3)x+=1 ?x,x*2 // note\r\n"
           "if(false)x=100 else ?x\n?\n"
           "if(x)then -- normal block spans lines\n?x+2\nend\n"
           "while(false);\n") console)
  (assert (= (table.concat lines "/") "2:4/3:6/3//5"))
  ;; A shorthand block must not consume the next line even when the next
  ;; statement looks like a call suffix. Nested functions can contain edits.
  (assert (= (run (.. "local x=0 if(false)x=1\n(function()x+=1 end)()\n"
                      "local f=function() if(x) return 42\nend return f()")
                  {}) 42))
  (each [_ [s l c] (ipairs [["x=?1" 17 3]
                            ["?1 f()" 17 4]
                            ["if a ?1" 17 6]
                            ["if(a) x=1 elseif b then x=2" 17 11]
                            ["a,b+=1" 17 4]
                            ["f()+=1" 17 1]
                            ["a+=1,2" 17 5]
                            ["a\n+=1" 18 1]
                            ["x+=\n3" 18 1]
                            ["x+=1+f\n(g)()" 18 1]
                            ["?[[a\nb]]" 17 1]
                            ["function f(...xs)end" 17 15]
                            ["local x<const> = 0" 17 8]
                            ["global x=1" 17 8]
                            ["a=^^2" 17 3]
                            ["a=%2" 17 3]
                            ["local goto=1" 17 7]])]
    (reject s l c)))

test

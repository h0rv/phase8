rockspec_format = '3.0'
package = 'phase8'
version = 'scm-1'
source = { url = 'git+https://github.com/h0rv/phase8.git', branch = 'main' }
description = {
  summary = 'Translate standard Lua to PICO-8 Lua and bundle local modules',
  homepage = 'https://github.com/h0rv/phase8',
  license = 'Not specified',
}
dependencies = { 'lua >= 5.4, < 5.6' }
build = { type = 'builtin', install = { bin = { phase8 = 'dist/phase8.lua', ['phase8-run'] = 'bin/phase8-run' } } }

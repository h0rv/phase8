rockspec_format = '3.0'
package = 'phase8'
version = 'scm-1'
source = { url = 'git+https://github.com/h0rv/phase8.git', branch = 'main' }
description = {
  summary = 'A Lua toolchain for PICO-8',
  homepage = 'https://github.com/h0rv/phase8',
  license = 'Not specified',
}
dependencies = { 'lua >= 5.4, < 5.6' }
build = {
  type = 'builtin',
  copy_directories = {}, -- Starter resources are embedded in the compiler.
  install = { bin = {
    phase8 = 'dist/phase8.lua',
    ['phase8-run'] = 'bin/phase8-run',
    ['phase8-project'] = 'scripts/phase8-project',
    ['phase8-dev'] = 'bin/phase8-dev',
    ['phase8-dev-reload.lua'] = 'scripts/dev-reload.lua',
    ['phase8-cart.lua'] = 'scripts/phase8-cart.lua',
    ['phase8-assets.py'] = 'scripts/phase8-assets.py',
    ['phase8-native.py'] = 'scripts/phase8-native.py',
  } },
}

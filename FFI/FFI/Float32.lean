/-
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré
-/
module

/-!
# `log1p` for `Float32`

This file binds `Float32.log1p` to the C99 function `log1pf`, which the core library does not
provide.
-/

public section

namespace Float32

/--
Computes `log (1 + x)`, accurately even for `x` close to `0`, where `Float32.log (1 + x)` loses
significant digits to the rounding of `1 + x`.

This function does not reduce in the kernel. It is implemented in compiled code by the C function
`log1pf`.
-/
@[extern "log1pf"] opaque log1p (x : Float32) : Float32

end Float32

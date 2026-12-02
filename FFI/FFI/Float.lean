/-
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré
-/
module

/-!
# `log1p` for `Float`

This file binds `Float.log1p` to the C99 function `log1p`, which the core library does not provide.
-/

public section

namespace Float

/--
Computes `log (1 + x)`, accurately even for `x` close to `0`, where `Float.log (1 + x)` loses
significant digits to the rounding of `1 + x`.

This function does not reduce in the kernel. It is implemented in compiled code by the C function
`log1p`.
-/
@[extern "log1p"] opaque log1p (x : Float) : Float

end Float

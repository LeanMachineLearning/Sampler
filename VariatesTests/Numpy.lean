/-
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré
-/
import Variates

/-!
# Tests against NumPy

Each expected value is what NumPy 2.5.5 draws from `numpy.random.default_rng(0)`, the floats being
compared through their bits, or the message of the error it raises.
-/

open Variates

/-- info: [4593697928905458753, 13817299636450051532, 4603943633965068397] -/
#guard_msgs in
#eval Id.run <| VariatesT.runWith 0 do
  return [(← standardNormal).toBits, (← standardNormal).toBits, (← standardNormal).toBits]

/-- info: [4604299501683979802, 4607270676298876618, 4581366103216777397] -/
#guard_msgs in
#eval VariatesT.runWith 0 do
  return [(← exponential).toBits, (← exponential).toBits, (← exponential).toBits]

/-- info: [850, 636, 511] -/
#guard_msgs in
#eval VariatesT.runWith 0 do
  return [← uniformInt 1000, ← uniformInt 1000, ← uniformInt 1000]

/-- info: [320, 301, 305] -/
#guard_msgs in
#eval VariatesT.runWith 0 do
  return [← binomial 1000 0.3, ← binomial 1000 0.3, ← binomial 1000 0.3]

/-- info: [3, 2, 1] -/
#guard_msgs in
#eval VariatesT.runWith 0 do
  return [← binomial 10 0.3, ← binomial 10 0.3, ← binomial 10 0.3]

/-- info: [7, 8, 9] -/
#guard_msgs in
#eval VariatesT.runWith 0 do
  return [← binomial 10 0.7, ← binomial 10 0.7, ← binomial 10 0.7]

/-- info: [680, 699, 695] -/
#guard_msgs in
#eval VariatesT.runWith 0 do
  return [← binomial 1000 0.7, ← binomial 1000 0.7, ← binomial 1000 0.7]

/-- info: [3, 1, 0] -/
#guard_msgs in
#eval VariatesT.runWith 0 do
  return [← uniformBoundedInt (-5) 5, ← uniformBoundedInt (-5) 5, ← uniformBoundedInt (-5) 5]

/-- info: [9, 7, 5] -/
#guard_msgs in
#eval VariatesT.runWith 0 do
  return [← uniformInt 10 true, ← uniformInt 10 true, ← uniformInt 10 true]

/-- info: [4615988949053893180, 4613508535442752620, 4611962810948084558] -/
#guard_msgs in
#eval VariatesT.runWith 0 do
  return [(← uniform 2 5).toBits, (← uniform 2 5).toBits, (← uniform 2 5).toBits]

/-- info: [4608314895953748240, 4604802629147647258, 4612318425823598646] -/
#guard_msgs in
#eval VariatesT.runWith 0 do
  return [(← normal 1 2).toBits, (← normal 1 2).toBits, (← normal 1 2).toBits]

/-- info: ["high - low < 0", "high - low < 0", "high - low range exceeds valid bounds",
  "high - low range exceeds valid bounds", "high - low range exceeds valid bounds"] -/
#guard_msgs (whitespace := lax) in
#eval [(1.0, 0.0), (0.0, -0.0), (0.0, 1.0 / 0.0), (0.0 / 0.0, 1.0), (-1e308, 1e308)].mapM
  fun (low, high) ↦ do
    try return toString (← (uniform low high).runWith 0) catch e => return toString e

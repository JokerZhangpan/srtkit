// Learn more about moon.mod configuration:
// https://docs.moonbitlang.com/en/latest/toolchain/moon/module.html
//
// To add a dependency, run this command in your terminal:
//   moon add moonbitlang/x
//
// Or manually declare it in `import`, for example:
// import {
//   "moonbitlang/x@0.4.6",
// }

name = "JokerZhangpan/srtkit"

version = "0.1.0"

readme = "README.mbt.md"

repository = ""

license = "Apache-2.0"

keywords = [ "subtitle", "srt", "webvtt", "cli" ]

preferred_target = "wasm"

description = "A small MoonBit toolkit for SRT subtitle files: parse, validate, shift timestamps, and convert SRT to WebVTT."

import {
  "moonbitlang/x@0.5.9",
}

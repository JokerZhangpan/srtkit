///|
/// srtkit CLI.
///
/// Usage:
///   srtkit check <file.srt>              validate a subtitle file
///   srtkit shift <file.srt> <ms> [out]   shift all timestamps by <ms>
///   srtkit vtt   <file.srt> [out]        convert SRT to WebVTT
///   srtkit demo                          run the built-in example
///
/// Build and run (native target, file IO):
///   moon run cmd/main --target native -- check examples/sample.srt

///|
let demo_srt : String = "1\n" +
  "00:00:01,000 --> 00:00:03,500\n" +
  "Hello, world.\n" +
  "\n" +
  "2\n" +
  "00:00:04,000 --> 00:00:06,250\n" +
  "Second cue\n" +
  "with two rows\n"

///|
fn print_usage() -> Unit {
  println("srtkit - SRT subtitle toolkit")
  println("usage:")
  println("  srtkit check <file.srt>")
  println("  srtkit shift <file.srt> <offset_ms> [out.srt]")
  println("  srtkit vtt <file.srt> [out.vtt]")
  println("  srtkit demo")
}

///|
fn run_demo() -> Unit {
  let cues = @srtkit.parse_srt(demo_srt)
  println("parsed " + cues.length().to_string() + " cues")
  let issues = @srtkit.check_cues(cues)
  println("issues: " + issues.length().to_string())
  println("--- shifted by +1500ms ---")
  println(@srtkit.format_srt(@srtkit.shift_cues(cues, 1500)))
  println("--- WebVTT ---")
  println(@srtkit.to_vtt(cues))
}

///|
fn load_cues(path : String) -> Array[@srtkit.Cue]? {
  try {
    let content = @fs.read_file_to_string(path)
    Some(@srtkit.parse_srt(content))
  } catch {
    _e => {
      println("error: cannot read " + path)
      None
    }
  }
}

///|
fn save_or_print(path : String?, content : String) -> Unit {
  match path {
    Some(p) =>
      try {
        @fs.write_string_to_file(p, content)
        println("wrote " + p)
      } catch {
        _e => println("error: cannot write " + p)
      }
    None => println(content)
  }
}

///|
fn main {
  let args = @env.args()
  // Find the subcommand inside argv (argv[0] is the program path).
  let mut cmd_at = -1
  let mut i = 0
  while i < args.length() {
    let a = args[i]
    if a == "check" || a == "shift" || a == "vtt" || a == "demo" || a == "help" {
      cmd_at = i
      break
    }
    i += 1
  }
  if cmd_at < 0 {
    print_usage()
    return
  }
  let cmd = args[cmd_at]
  let rest : Array[String] = []
  let mut j = cmd_at + 1
  while j < args.length() {
    rest.push(args[j])
    j += 1
  }
  if cmd == "demo" {
    run_demo()
  } else if cmd == "help" {
    print_usage()
  } else if cmd == "check" {
    if rest.length() < 1 {
      print_usage()
      return
    }
    match load_cues(rest[0]) {
      Some(cues) => {
        let issues = @srtkit.check_cues(cues)
        if issues.length() == 0 {
          println("ok: " + cues.length().to_string() + " cues, no issues found")
        } else {
          println(issues.length().to_string() + " issue(s):")
          for issue in issues {
            println("  - " + issue)
          }
        }
      }
      None => ()
    }
  } else if cmd == "shift" {
    if rest.length() < 2 {
      print_usage()
      return
    }
    match @srtkit.parse_offset(rest[1]) {
      Some(offset) =>
        match load_cues(rest[0]) {
          Some(cues) => {
            let out = if rest.length() >= 3 { Some(rest[2]) } else { None }
            save_or_print(
              out,
              @srtkit.format_srt(@srtkit.shift_cues(cues, offset)),
            )
          }
          None => ()
        }
      None => println("error: offset must be an integer number of milliseconds")
    }
  } else if cmd == "vtt" {
    if rest.length() < 1 {
      print_usage()
      return
    }
    match load_cues(rest[0]) {
      Some(cues) => {
        let out = if rest.length() >= 2 { Some(rest[1]) } else { None }
        save_or_print(out, @srtkit.to_vtt(cues))
      }
      None => ()
    }
  }
}

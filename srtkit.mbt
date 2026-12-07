///|
/// srtkit: a small, dependency-free toolkit for SRT subtitle files.
///
/// Core features:
/// - parse SRT text into cues and format cues back to SRT (round-trip)
/// - shift all cue timestamps by a millisecond offset (clamped at zero)
/// - convert SRT cues to WebVTT
/// - validate cues (overlaps, reversed ranges, empty text, ordering)

///|
/// A single subtitle cue. Times are milliseconds from the start of the media.
#derive(Eq, Debug)
pub struct Cue {
  index : Int32
  start_ms : Int32
  end_ms : Int32
  text : String
}

///|
pub fn Cue::new(
  index : Int32,
  start_ms : Int32,
  end_ms : Int32,
  text : String,
) -> Cue {
  { index, start_ms, end_ms, text, }
}

///|
/// Return a copy of the cue shifted by `offset` milliseconds.
/// Start and end are clamped so they never go below zero.
pub fn Cue::shifted(self : Cue, offset : Int32) -> Cue {
  let start = self.start_ms + offset
  let end = self.end_ms + offset
  {
    index: self.index,
    start_ms: if start < 0 {
      0
    } else {
      start
    },
    end_ms: if end < 0 {
      0
    } else {
      end
    },
    text: self.text,
  }
}

///|
fn is_digit(ch : Char) -> Bool {
  ch >= '0' && ch <= '9'
}

///|
fn digit_value(ch : Char) -> Int32 {
  ch.to_int() - '0'.to_int()
}

///|
/// Parse a timestamp of the form `HH:MM:SS,mmm` (SRT) or `HH:MM:SS.mmm`
/// (WebVTT) into milliseconds. The fractional part may have 1-3 digits.
/// Returns `None` when the input is not a well-formed timestamp.
pub fn parse_timestamp(s : String) -> Int32? {
  let fields : Array[Int32] = []
  let mut current = 0
  let mut has_digit = false
  let mut frac_digits = 0
  let mut in_fraction = false
  for ch in s {
    if is_digit(ch) {
      current = current * 10 + digit_value(ch)
      has_digit = true
      if in_fraction {
        frac_digits += 1
      }
    } else if ch == ':' || ch == ',' || ch == '.' {
      if !has_digit {
        return None
      }
      fields.push(current)
      current = 0
      has_digit = false
      if ch == ',' || ch == '.' {
        in_fraction = true
      }
    } else {
      return None
    }
  }
  if !has_digit {
    return None
  }
  fields.push(current)
  if fields.length() != 4 {
    return None
  }
  let hours = fields[0]
  let minutes = fields[1]
  let seconds = fields[2]
  let mut millis = fields[3]
  if frac_digits == 1 {
    millis = millis * 100
  } else if frac_digits == 2 {
    millis = millis * 10
  } else if frac_digits != 3 {
    return None
  }
  if minutes >= 60 || seconds >= 60 {
    return None
  }
  Some(((hours * 60 + minutes) * 60 + seconds) * 1000 + millis)
}

///|
fn pad_left(n : Int32, width : Int32) -> String {
  let raw = n.to_string()
  let sb = StringBuilder()
  let mut missing = width - raw.length()
  while missing > 0 {
    sb.write_char('0')
    missing -= 1
  }
  sb.write_string(raw)
  sb.to_string()
}

///|
/// Format milliseconds as `HH:MM:SS,mmm` (SRT style, comma separator).
pub fn format_timestamp(ms : Int32) -> String {
  format_timestamp_with(ms, ',')
}

///|
/// Format milliseconds as a timestamp using `sep` as the separator before
/// the fractional part (`,` for SRT, `.` for WebVTT).
pub fn format_timestamp_with(ms : Int32, sep : Char) -> String {
  let total = if ms < 0 { 0 } else { ms }
  let millis = total % 1000
  let total_seconds = total / 1000
  let seconds = total_seconds % 60
  let total_minutes = total_seconds / 60
  let minutes = total_minutes % 60
  let hours = total_minutes / 60
  let sb = StringBuilder()
  sb.write_string(pad_left(hours, 2))
  sb.write_char(':')
  sb.write_string(pad_left(minutes, 2))
  sb.write_char(':')
  sb.write_string(pad_left(seconds, 2))
  sb.write_char(sep)
  sb.write_string(pad_left(millis, 3))
  sb.to_string()
}

///|
fn chars_of(s : String) -> Array[Char] {
  let chars : Array[Char] = []
  for ch in s {
    chars.push(ch)
  }
  chars
}

///|
fn string_of_range(chars : Array[Char], from : Int32, until : Int32) -> String {
  let sb = StringBuilder()
  let mut i = from
  while i < until && i < chars.length() {
    sb.write_char(chars[i])
    i += 1
  }
  sb.to_string()
}

///|
/// Trim spaces, tabs and carriage returns from both ends of a string.
pub fn trim(s : String) -> String {
  let chars = chars_of(s)
  let mut start = 0
  let mut end = chars.length()
  while start < end &&
        (chars[start] == ' ' || chars[start] == '\t' || chars[start] == '\r') {
    start += 1
  }
  while end > start &&
        (
          chars[end - 1] == ' ' ||
          chars[end - 1] == '\t' ||
          chars[end - 1] == '\r'
        ) {
    end -= 1
  }
  string_of_range(chars, start, end)
}

///|
fn parse_int_lenient(s : String) -> Int32? {
  let t = trim(s)
  if t.length() == 0 {
    return None
  }
  let mut value = 0
  let mut negative = false
  let mut seen_digit = false
  let mut first = true
  for ch in t {
    if first && ch == '-' {
      negative = true
    } else if is_digit(ch) {
      value = value * 10 + digit_value(ch)
      seen_digit = true
    } else {
      return None
    }
    first = false
  }
  if !seen_digit {
    return None
  }
  Some(if negative { -value } else { value })
}

///|
/// Parse an integer argument such as a millisecond offset (`-1500`, `2000`).
pub fn parse_offset(s : String) -> Int32? {
  parse_int_lenient(s)
}

///|
fn split_timing_line(line : String) -> (String, String)? {
  let chars = chars_of(line)
  let n = chars.length()
  let mut arrow_at = -1
  let mut i = 0
  while i + 4 < n {
    if chars[i] == ' ' &&
      chars[i + 1] == '-' &&
      chars[i + 2] == '-' &&
      chars[i + 3] == '>' &&
      chars[i + 4] == ' ' {
      arrow_at = i
      break
    }
    i += 1
  }
  if arrow_at < 0 {
    return None
  }
  Some(
    (
      trim(string_of_range(chars, 0, arrow_at)),
      trim(string_of_range(chars, arrow_at + 5, n)),
    ),
  )
}

///|
/// Parse SRT text into cues. Blocks whose timing line cannot be parsed are
/// skipped, so a partially damaged file still yields its readable cues.
/// A leading UTF-8 BOM and CRLF line endings are tolerated.
pub fn parse_srt(content : String) -> Array[Cue] {
  let chars = chars_of(content)
  let mut start_at = 0
  if chars.length() > 0 && chars[0].to_int() == 0xFEFF {
    start_at = 1
  }
  // Split into lines.
  let lines : Array[String] = []
  let mut sb = StringBuilder()
  let mut i = start_at
  while i < chars.length() {
    let ch = chars[i]
    if ch == '\n' {
      lines.push(sb.to_string())
      sb = StringBuilder()
    } else if ch != '\r' {
      sb.write_char(ch)
    }
    i += 1
  }
  lines.push(sb.to_string())
  // Group lines into blocks separated by blank lines.
  let cues : Array[Cue] = []
  let mut block : Array[String] = []
  let flush = fn() -> Unit {
    if block.length() >= 2 {
      match parse_int_lenient(block[0]) {
        Some(index) =>
          match split_timing_line(block[1]) {
            Some((from, to)) =>
              match (parse_timestamp(from), parse_timestamp(to)) {
                (Some(start_ms), Some(end_ms)) => {
                  let text_sb = StringBuilder()
                  let mut t = 2
                  while t < block.length() {
                    if t > 2 {
                      text_sb.write_char('\n')
                    }
                    text_sb.write_string(block[t])
                    t += 1
                  }
                  cues.push({
                    index,
                    start_ms,
                    end_ms,
                    text: text_sb.to_string(),
                  })
                }
                _ => ()
              }
            None => ()
          }
        None => ()
      }
    }
    block = []
  }
  for line in lines {
    if trim(line).length() == 0 {
      flush()
    } else {
      block.push(line)
    }
  }
  flush()
  cues
}

///|
/// Format cues back into SRT text. Cues are renumbered from 1 in order.
pub fn format_srt(cues : Array[Cue]) -> String {
  let sb = StringBuilder()
  let mut n = 0
  for cue in cues {
    n += 1
    if n > 1 {
      sb.write_char('\n')
    }
    sb.write_string(n.to_string())
    sb.write_char('\n')
    sb.write_string(format_timestamp(cue.start_ms))
    sb.write_string(" --> ")
    sb.write_string(format_timestamp(cue.end_ms))
    sb.write_char('\n')
    sb.write_string(cue.text)
    sb.write_char('\n')
  }
  sb.to_string()
}

///|
/// Shift every cue by `offset` milliseconds (negative shifts are clamped
/// so no timestamp goes below zero).
pub fn shift_cues(cues : Array[Cue], offset : Int32) -> Array[Cue] {
  cues.map(fn(cue) { cue.shifted(offset) })
}

///|
/// Convert cues to a WebVTT document.
pub fn to_vtt(cues : Array[Cue]) -> String {
  let sb = StringBuilder()
  sb.write_string("WEBVTT\n\n")
  for cue in cues {
    sb.write_string(format_timestamp_with(cue.start_ms, '.'))
    sb.write_string(" --> ")
    sb.write_string(format_timestamp_with(cue.end_ms, '.'))
    sb.write_char('\n')
    sb.write_string(cue.text)
    sb.write_string("\n\n")
  }
  sb.to_string()
}

///|
/// Validate cues and return a list of human-readable problems (empty when
/// the cues look fine). Checks: end after start, non-empty text, cues in
/// chronological order, and no overlap with the previous cue.
pub fn check_cues(cues : Array[Cue]) -> Array[String] {
  let issues : Array[String] = []
  let mut prev : Cue? = None
  for cue in cues {
    let label = "cue " + cue.index.to_string()
    if cue.end_ms <= cue.start_ms {
      issues.push(label + ": end time is not after start time")
    }
    if trim(cue.text).length() == 0 {
      issues.push(label + ": empty text")
    }
    match prev {
      Some(p) =>
        if cue.start_ms < p.start_ms {
          issues.push(label + ": starts before the previous cue")
        } else if cue.start_ms < p.end_ms {
          issues.push(label + ": overlaps the previous cue")
        }
      None => ()
    }
    prev = Some(cue)
  }
  issues
}

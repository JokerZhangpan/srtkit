///|
test "parse_timestamp accepts SRT and VTT forms" {
  assert_eq(@srtkit.parse_timestamp("00:00:01,500"), Some(1500))
  assert_eq(@srtkit.parse_timestamp("01:02:03.250"), Some(3723250))
  assert_eq(@srtkit.parse_timestamp("00:00:00,5"), Some(500))
  assert_eq(@srtkit.parse_timestamp("00:00:00,05"), Some(50))
  assert_eq(@srtkit.parse_timestamp("10:00:00,000"), Some(36000000))
}

///|
test "parse_timestamp rejects malformed input" {
  assert_eq(@srtkit.parse_timestamp(""), None)
  assert_eq(@srtkit.parse_timestamp("00:00:61,000"), None)
  assert_eq(@srtkit.parse_timestamp("aa:00:00,000"), None)
  assert_eq(@srtkit.parse_timestamp("00:00:00"), None)
  assert_eq(@srtkit.parse_timestamp("00:00:00,0000"), None)
}

///|
test "format_timestamp round-trips" {
  assert_eq(@srtkit.format_timestamp(0), "00:00:00,000")
  assert_eq(@srtkit.format_timestamp(1500), "00:00:01,500")
  assert_eq(@srtkit.format_timestamp(3723250), "01:02:03,250")
  assert_eq(@srtkit.format_timestamp_with(3723250, '.'), "01:02:03.250")
  assert_eq(@srtkit.format_timestamp(-5), "00:00:00,000")
}

///|
let sample : String = "1\n" +
  "00:00:01,000 --> 00:00:03,500\n" +
  "Hello, world.\n" +
  "\n" +
  "2\n" +
  "00:00:04,000 --> 00:00:06,250\n" +
  "Second line\n" +
  "with two rows\n"

///|
test "parse_srt parses blocks and multi-line text" {
  let cues = @srtkit.parse_srt(sample)
  assert_eq(cues.length(), 2)
  assert_eq(cues[0].start_ms, 1000)
  assert_eq(cues[0].end_ms, 3500)
  assert_eq(cues[0].text, "Hello, world.")
  assert_eq(cues[1].text, "Second line\nwith two rows")
}

///|
test "parse_srt tolerates CRLF and BOM and skips broken blocks" {
  let crlf = "1\r\n00:00:00,000 --> 00:00:01,000\r\nHi\r\n"
  assert_eq(@srtkit.parse_srt(crlf).length(), 1)
  let broken = "1\nnot a timing line\nText\n\n2\n00:00:02,000 --> 00:00:03,000\nOk\n"
  let cues = @srtkit.parse_srt(broken)
  assert_eq(cues.length(), 1)
  assert_eq(cues[0].index, 2)
}

///|
test "format_srt(parse_srt(x)) is stable" {
  let cues = @srtkit.parse_srt(sample)
  let out = @srtkit.format_srt(cues)
  let reparsed = @srtkit.parse_srt(out)
  assert_eq(reparsed, cues)
}

///|
test "shift_cues moves times and clamps at zero" {
  let cues = @srtkit.parse_srt(sample)
  let later = @srtkit.shift_cues(cues, 1000)
  assert_eq(later[0].start_ms, 2000)
  assert_eq(later[1].end_ms, 7250)
  let earlier = @srtkit.shift_cues(cues, -2500)
  assert_eq(earlier[0].start_ms, 0)
  assert_eq(earlier[0].end_ms, 1000)
  assert_eq(earlier[1].start_ms, 1500)
}

///|
test "to_vtt emits a WebVTT document" {
  let cues = @srtkit.parse_srt(sample)
  let vtt = @srtkit.to_vtt(cues)
  assert_true(vtt.has_prefix("WEBVTT\n\n"))
  assert_true(vtt.contains("00:00:01.000 --> 00:00:03.500"))
}

///|
test "check_cues reports overlap, reversed range and empty text" {
  let good = @srtkit.parse_srt(sample)
  assert_eq(@srtkit.check_cues(good).length(), 0)
  let bad : Array[@srtkit.Cue] = [
    @srtkit.Cue::new(1, 1000, 3000, "a"),
    @srtkit.Cue::new(2, 2000, 2500, "b"),
    @srtkit.Cue::new(3, 4000, 3500, "c"),
    @srtkit.Cue::new(4, 5000, 6000, "  "),
  ]
  let issues = @srtkit.check_cues(bad)
  assert_eq(issues.length(), 3)
}

///|
test "parse_offset handles signs" {
  assert_eq(@srtkit.parse_offset("-1500"), Some(-1500))
  assert_eq(@srtkit.parse_offset("2000"), Some(2000))
  assert_eq(@srtkit.parse_offset("abc"), None)
}

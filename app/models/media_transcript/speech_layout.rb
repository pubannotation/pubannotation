# Maps the spoken segments, in transcript order, to the text and offsets in the Doc body.
class MediaTranscript::SpeechLayout
  attr_reader :speech_segments

  def initialize(segments)
    @speech_segments = segments.select(&:speech?)
  end

  def speech_text
    *leading, last = speech_segments
    leading.map { |segment| segment.text + segment.separator_after }.join + last&.text.to_s
  end

  def speech_segment_spans
    position = 0
    speech_segments.map do |segment|
      char_end = position + segment.text.length
      span = { begin: position, end: char_end, start_ms: segment.start_ms }
      position = char_end + segment.separator_after.length
      span
    end
  end

  def body_span_of(segment)
    index = speech_segments.index(segment)
    speech_segment_spans[index] if index
  end

  def segment_block_spans
    speech_segment_spans.map { it.values_at(:begin, :end) }
  end
end

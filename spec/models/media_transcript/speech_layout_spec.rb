# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MediaTranscript::SpeechLayout do
  let(:music) { build(:segment, :without_transcript, text: '(music)') }

  it 'maps speech to character offsets across a line break and an omitted non-speech label' do
    first = build(:segment, :without_transcript, text: '朝日', start_ms: 0, line_break_after: true)
    last = build(:segment, :without_transcript, text: '空', start_ms: 600)
    layout = described_class.new([first, music, last])

    expect(layout.speech_segments).to eq([first, last])
    expect(layout.speech_text).to eq("朝日\n空")
    expect(layout.speech_segment_spans).to eq([
      { begin: 0, end: 2, start_ms: 0 },
      { begin: 3, end: 4, start_ms: 600 }
    ])
    expect(layout.body_span_of(last)).to eq({ begin: 3, end: 4, start_ms: 600 })
    expect(layout.body_span_of(music)).to be_nil
    expect(layout.segment_block_spans).to eq([[0, 2], [3, 4]])
  end

  it 'produces an empty body and no spans when all segments are non-speech' do
    layout = described_class.new([music])

    expect(layout.speech_text).to eq('')
    expect(layout.speech_segment_spans).to be_empty
    expect(layout.segment_block_spans).to be_empty
    expect(layout.body_span_of(music)).to be_nil
  end
end

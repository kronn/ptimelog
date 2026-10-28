# frozen_string_literal: true

require 'spec_helper'

describe Ptimelog::Command::Upload do
  subject(:cmd) { described_class.new }

  include_context 'mocked timelog'

  before do
    Ptimelog::Configuration.instance['base_url'] = 'https://puzzletime.example.net'
  end

  it 'opens a browser with a configured domain' do
    allow(cmd).to receive(:puts)

    expect(cmd).to receive(:xdg_open).with(
      %r{https://puzzletime.example.net}, silent: true
    ).exactly(5).times

    cmd.execute(mocked_timelog_date)
  end

  it 'states which date is being uploaded' do
    allow(cmd).to receive(:xdg_open)

    expect { cmd.execute(mocked_timelog_date) }
      .to output(/Uploading #{mocked_timelog_date}/).to_stdout
  end
end

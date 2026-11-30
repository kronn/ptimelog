# frozen_string_literal: true

require 'spec_helper'

describe Ptimelog::Command::Summarize do
  subject(:cmd) { described_class.new }

  before do
    settings = Ptimelog::Configuration.instance

    settings['obsidian'] = true
    settings['timelog'] = false
    settings['obsidian_vault'] = fixtures_dir / 'datasources' / 'operon-vault'
  end

  # the fixtures track October 2026, so 'october' needs a November to look back from
  def summarize(date = 'october', &)
    Timecop.travel('2026-11-02') { cmd.execute(date, &) }
  end

  it 'titles the report with the spelled-out month' do
    expect { summarize }.to output(/\AOctober 2026\n/).to_stdout
  end

  it 'groups by nothing else, a day is no group of its own' do
    expect { summarize }.not_to output(/2026-10-0/).to_stdout
  end

  it 'adds up the time of a ticket across the days of the month' do
    # the task was tracked for two hours on the 6th and one hour on the 7th
    expect { summarize }.to output(/^03:00 \| HIT-4711: Release \| hit sac$/).to_stdout
  end

  it 'adds up the sessions of a ticket within a day, too' do
    expect { summarize }.to output(/^02:00 \| HIT-1657: HIT-12345: Zeug machen \| hit sac mv$/).to_stdout
  end

  it 'keeps the entries without a ticket apart, there is nothing to merge them by' do
    expect { summarize }
      .to output(/02:00 \| Anpassungen.*01:00 \| Anpassungen.*01:00 \| Anpassungen/m).to_stdout
  end

  it 'lists no time of day, a report has no use for it' do
    expect { summarize }.not_to output(/08:30 -|- 10:30/).to_stdout
  end

  it 'totals the time of the whole month' do
    expect { summarize }.to output(/Total work done: 13:00 hours/).to_stdout
  end

  context 'with a tag filter' do
    before { cmd.options.parse(%w[--tag hit]) }

    it 'drops the entries without that tag' do
      expect { summarize }.not_to output(/Rechnung|Arzt/).to_stdout
    end

    it 'totals only the entries it kept' do
      expect { summarize }.to output(/Total work done: 09:00 hours/).to_stdout
    end
  end

  context 'without any matching entry' do
    before { cmd.options.parse(%w[--tag unused]) }

    it 'prints nothing at all, not even an empty month' do
      expect { summarize }.not_to output.to_stdout
    end
  end

  context 'when a single day is requested' do
    it 'is titled by that day' do
      expect { summarize('2026-10-06') }.to output(/\A2026-10-06\n/).to_stdout
    end

    it 'totals only that day' do
      expect { summarize('2026-10-06') }.to output(/Total work done: 05:00 hours/).to_stdout
    end
  end
end

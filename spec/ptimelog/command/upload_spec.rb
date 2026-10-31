# frozen_string_literal: true

require 'spec_helper'

describe Ptimelog::Command::Upload do
  subject(:cmd) { described_class.new }

  before do
    Ptimelog::Configuration.instance['base_url'] = 'https://puzzletime.example.net'
  end

  def uploads_with(param)
    urls.select { |url| url.include?(param) }
  rescue NameError => e
    warn 'You need to register urls in order to match against them. Read the spec for examples.'
    raise e
  end

  context 'with timelog as datasource' do
    include_context 'mocked timelog'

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

    context 'with --durations' do
      let(:urls) { [] }

      before do
        cmd.options.parse(%w[--durations])

        allow(cmd).to receive(:puts)
        allow(cmd).to receive(:xdg_open) { |url, **| urls << url }
      end

      it 'sums up the hours of a ticket, even over a gap' do
        cmd.execute(mocked_timelog_date)

        # the two entries of 12345 are 2.00h and 1.25h long
        expect(urls).to have(4).items
        expect(uploads_with('ordertime[ticket]=12345').first).to include 'ordertime[hours]=3.25'
      end

      it 'uploads no times, as puzzletime only takes one of both' do
        cmd.execute(mocked_timelog_date)

        expect(uploads_with('from_start_time')).to be_empty
        expect(uploads_with('to_end_time')).to be_empty
      end
    end

    context 'with a tag filter' do
      let(:urls) { [] }

      before do
        cmd.options.parse(%w[--tag webapp])

        allow(cmd).to receive(:puts)
        allow(cmd).to receive(:xdg_open) { |url, **| urls << url }
      end

      it 'uploads the entries carrying the tag' do
        cmd.execute(mocked_timelog_date)

        expect(urls).to have(2).items
        expect(uploads_with('ordertime[ticket]=12345')).to have(2).items
      end

      it 'uploads nothing for an entry tagged otherwise' do
        cmd.execute(mocked_timelog_date)

        expect(uploads_with('ordertime[ticket]=23456')).to be_empty
      end
    end
  end

  context 'with obsidian as datasource' do
    let(:date) { '2026-10-07' }

    before do
      Ptimelog::Configuration.instance['timelog'] = false
      Ptimelog::Configuration.instance['obsidian'] = true
      Ptimelog::Configuration.instance['obsidian_vault'] = fixtures_dir / 'datasources' / 'operon-vault'
    end

    it 'opens a browser for every session tracked in the vault' do
      allow(cmd).to receive(:puts)

      expect(cmd).to receive(:xdg_open).with(
        %r{https://puzzletime.example.net}, silent: true
      ).exactly(8).times

      cmd.execute(date)
    end

    context 'with --durations' do
      let(:urls) { [] }

      before do
        cmd.options.parse(%w[--durations])

        allow(cmd).to receive(:puts)
        allow(cmd).to receive(:xdg_open) { |url, **| urls << url }
      end

      it 'sums up the sessions of a ticket, which are tracked apart' do
        cmd.execute(date)

        # HIT-1657 is tracked from 11:00 to 12:00 and again from 14:00 to 15:00
        expect(urls).to have(7).items
        expect(uploads_with('ordertime[ticket]=HIT-1657').first).to include 'ordertime[hours]=2.00'
      end

      it 'keeps the sessions without a ticket apart, as nothing identifies them' do
        cmd.execute(date)

        expect(uploads_with('ordertime[description]=Anpassungen%20reviewen')).to have(2).items
      end
    end

    context 'with a tag filter' do
      let(:urls) { [] }

      before do
        cmd.options.parse(%w[--tag hit --tag sac])

        allow(cmd).to receive(:puts)
        allow(cmd).to receive(:xdg_open) { |url, **| urls << url }
      end

      it 'uploads only the sessions carrying every wanted tag' do
        cmd.execute(date)

        # HIT-4711 is tagged 'hit sac' and HIT-1657 'hit sac mv'
        expect(urls).to have(3).items
        expect(uploads_with('ordertime[ticket]=HIT-4711')).to have(1).item
        expect(uploads_with('ordertime[ticket]=HIT-1657')).to have(2).items
      end

      it 'drops a session carrying only some of them' do
        cmd.execute(date)

        # 'Anpassungen reviewen' is tagged 'hit sup sww', so 'sac' is missing
        expect(uploads_with('ordertime[description]=Anpassungen%20reviewen')).to be_empty
      end
    end
  end
end

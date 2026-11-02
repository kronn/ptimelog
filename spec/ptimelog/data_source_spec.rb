# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Ptimelog::DataSource do
  subject(:data_source) { described_class.new(settings, day) }

  let(:settings) { Ptimelog::Configuration.instance }
  let(:day) { '2026-10-07' }

  describe 'with timelog as datasource' do
    before do
      settings['obsidian'] = false
      settings['timelog'] = true
    end

    context 'when a whole month is requested' do
      let(:day) { '2026-10-01'..'2026-10-31' }

      # NamedDate would resolve the range to :all, which silently shows every day ever
      it 'refuses, instead of reporting the whole timelog' do
        expect { data_source.entries }.to raise_error(Ptimelog::Error, /month/)
      end
    end
  end

  describe 'with obsidian as datasource' do
    before do
      settings['obsidian'] = true
      settings['timelog'] = false
      settings['obsidian_vault'] = fixtures_dir / 'datasources' / 'operon-vault'
    end

    it 'reads the time Operon tracked' do
      expect(data_source.backend).to be_a(Ptimelog::Operon)
    end

    it 'groups the entries by day, as every command expects' do
      expect(data_source.entries.keys).to eq [day]
      expect(data_source.entries[day].size).to eq 8
    end

    context 'when a whole month is requested' do
      let(:day) { '2026-10-01'..'2026-10-31' }

      it 'groups the entries by their own day' do
        expect(data_source.entries.keys).to eq %w[2026-10-06 2026-10-07]
        expect(data_source.entries['2026-10-06'].size).to eq 3
      end
    end

    it 'has no single file, an entry can come from any note' do
      expect(data_source.file).to be_a NullPathname
    end
  end
end

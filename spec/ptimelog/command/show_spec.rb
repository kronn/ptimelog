# frozen_string_literal: true

require 'spec_helper'

describe Ptimelog::Command::Show do
  subject(:cmd) { described_class.new }

  context 'with timelog as datasource' do
    include_context 'mocked timelog'

    it 'shows every entry of the day' do
      expect { cmd.execute(mocked_timelog_date) }
        .to output(/12345.*23456/m).to_stdout
    end

    context 'with a tag filter' do
      before { cmd.options.parse(%w[--tag webapp]) }

      it 'keeps the entries carrying the tag' do
        expect { cmd.execute(mocked_timelog_date) }
          .to output(/12345/).to_stdout
      end

      it 'drops the entries without that tag' do
        expect { cmd.execute(mocked_timelog_date) }
          .not_to output(/23456|handover/).to_stdout
      end

      it 'sums up only the entries it kept' do
        # the two entries of 12345 are 2.00h and 1.25h long
        expect { cmd.execute(mocked_timelog_date) }
          .to output(/Total work done: 03:15 hours/).to_stdout
      end
    end

    context 'without any matching entry' do
      before { cmd.options.parse(%w[--tag unused]) }

      it 'prints nothing at all, not even an empty day' do
        expect { cmd.execute(mocked_timelog_date) }.not_to output.to_stdout
      end
    end
  end
end

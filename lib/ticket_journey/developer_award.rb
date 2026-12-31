module TicketJourney
  # Award rules are separate from the underlying Periodic calculations. Never
  # change existing dashboard populations to improve an award score.
  module DeveloperAward
    PERMISSION = :view_developer_of_the_month
    CRITERIA = {
      'delivery' => { label: 'Delivery', unit: '%', weight: 40, target: 90, limit: 60 },
      'quality' => { label: 'Quality', unit: '%', weight: 30, target: 90, limit: 70 },
      'efficiency' => { label: 'Efficiency', unit: 'CW/h', weight: 20, target: 1.5, limit: 1 },
      'age' => { label: 'Ticket Age', unit: 'days', weight: 10, target: 10, limit: 20 }
    }.freeze
    DEFAULTS = CRITERIA.each_with_object({}) do |(key, criterion), defaults|
      %i[weight target limit].each { |field| defaults["award_#{key}_#{field}"] = criterion.fetch(field).to_s }
    end.merge('award_minimum_tickets' => '0', 'award_minimum_score' => '0').freeze

    # Hadi's approved implementation handover (V01HA, 31 Dec 2026) specifies
    # V10HA award rules. Do not replace legacy settings or activate this policy
    # for an official month until acceptance and baseline/approval support exist.
    V10HA_DEFAULTS = DEFAULTS.merge('award_delivery_target' => '100',
      'award_delivery_limit' => '93', 'award_quality_target' => '100',
      'award_quality_limit' => '60').freeze

    def self.v10ha_config
      V10HA_DEFAULTS.transform_values { |value| number(value) }
    end

    def self.v10ha_baseline_setters(settings)
      raw = settings['award_v10ha_baseline_setter_ids'].to_s.strip
      return [] if raw.empty?
      ids = raw.split(/[\s,]+/)
      return [] unless ids.size == 3 && ids.uniq.size == 3 && ids.all? { |id| id.match?(/\A[1-9]\d*\z/) }
      ids.map(&:to_i)
    end

    # A known qualifying failure is sufficient; zero requires complete coverage.
    # Count distinct issue IDs, not incidents. Accept/exclude review decisions
    # must never be passed to this raw eligibility check.
    def self.v10ha_quality_gate(rows, complete:)
      failures = rows.select { |row| row[:return_count].is_a?(Integer) && row[:return_count] >= 4 &&
        row[:events].is_a?(Array) && row[:events].size >= 4 }
        .map { |row| row[:id] }.uniq.sort
      verified = complete && rows.all? do |row|
        row[:return_count].is_a?(Integer) && row[:return_count] >= 0 &&
          row[:events].is_a?(Array) && row[:events].size == row[:return_count]
      end
      { check: failures.any? ? 'Ineligible' : (verified ? 'Pass' : 'Pending'),
        count: verified || failures.any? ? failures.size : nil, ids: failures,
        complete: verified }
    end

    def self.number(value)
      # Exact decimal arithmetic for the scoring and redline comparisons.
      return value if value.is_a?(Rational)
      return if value.nil? || !Float(value.to_s, exception: false)&.finite?
      Rational(value.to_s, exception: false)
    end

    def self.config(settings)
      DEFAULTS.to_h { |key, default| [key, number(settings.fetch(key, default))] }
    end

    def self.valid_config?(config)
      return false unless config.values.all? { |value| value && value >= 0 }
      return false unless CRITERIA.keys.sum { |key| config.fetch("award_#{key}_weight") } == 100
      return false unless CRITERIA.keys.all? { |key| config.fetch("award_#{key}_weight").positive? && config.fetch("award_#{key}_target").positive? }
      return false unless %w[delivery quality].all? { |key| config.fetch("award_#{key}_limit") <= config.fetch("award_#{key}_target") && config.fetch("award_#{key}_target") <= 100 }
      return false unless config['award_efficiency_limit'] <= config['award_efficiency_target'] && config['award_age_limit'] >= config['award_age_target']
      config['award_minimum_tickets'].denominator == 1 && config['award_minimum_score'] <= 100
    end

    def self.ratio(numerator, denominator)
      n, d = number(numerator), number(denominator)
      n / d if n && d && n >= 0 && d.positive?
    end

    def self.score(actuals, config, delivered_count:, unavailable: {}, quality_gate: nil)
      criteria = CRITERIA.to_h do |key, definition|
        actual = number(actuals[key])
        # Invalid values never become healthy zeroes.
        actual = nil if actual && (actual.negative? || (key == 'quality' && actual > 100))
        target, limit, weight = %w[target limit weight].map { |field| config.fetch("award_#{key}_#{field}") }
        normalized = if actual && !unavailable[key]
          case key
          when 'efficiency' then [actual / target * 100, 100].min
          when 'age' then actual.zero? ? 100 : [target / actual * 100, 100].min
          else [actual, 100].min
          end
        end
        check = if normalized.nil? then 'Pending'
                elsif key == 'age' ? actual <= limit : actual >= limit then 'Pass'
                else 'Ineligible'
                end
        if key == 'quality' && quality_gate
          check = if check == 'Ineligible' || quality_gate[:check] == 'Ineligible'
            'Ineligible'
          elsif check == 'Pending' || quality_gate[:check] == 'Pending'
            'Pending'
          else
            'Pass'
          end
        end
        [key, definition.merge(actual: actual, target: target, limit: limit, weight: weight,
          normalized: normalized, points: normalized && normalized * weight / 100, check: check, reason: unavailable[key])]
      end
      points = criteria.values.map { |item| item[:points] }
      total = points.sum if points.none?(&:nil?)
      low_volume = delivered_count < config['award_minimum_tickets']
      below_score = total && total < config['award_minimum_score']
      eligibility = if below_score || criteria.values.any? { |item| item[:check] == 'Ineligible' }
        'Ineligible'
      elsif total.nil? || low_volume || criteria.values.any? { |item| item[:check] == 'Pending' }
        'Pending'
      else
        'Pass'
      end
      { criteria: criteria, total: total, eligibility: eligibility, low_volume: low_volume, below_score: below_score,
        quality_gate: quality_gate }
    end

    def self.rank(entries)
      scored, pending = entries.partition { |entry| !entry[:total].nil? }
      ordered = scored.sort_by { |entry| [-entry[:total], -entry[:criteria]['quality'][:actual], entry[:owner].id] }
      previous = nil
      ordered.each_with_index do |entry, i|
        key = [entry[:total], entry[:criteria]['quality'][:actual]]
        entry[:rank] = previous == key ? ordered[i - 1][:rank] : i + 1
        previous = key
      end
      ordered + pending
    end

    def self.leader(entries)
      return { message: 'Selection pending: incomplete eligible results could affect the outcome.' } if entries.any? { |entry| entry[:eligibility] == 'Pending' }
      eligible = entries.select { |entry| entry[:eligibility] == 'Pass' }
      return { message: 'No candidate meets all configured eligibility checks.' } if eligible.empty?
      first, second = eligible.first(2)
      if second && first[:total] == second[:total] && first[:criteria]['quality'][:actual] == second[:criteria]['quality'][:actual]
        return { message: 'Selection pending: exact tie after Quality tie-break.' }
      end
      { owner: first[:owner], message: 'Provisional leader only; official approval and baseline verification are required.' }
    end
  end
end

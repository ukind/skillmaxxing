# Structured Output Format

The agent-skills-system supports optional structured output for routing decisions, enabling automated evaluation and improved observability.

## Schema

See [`evals/structured-output-schema.json`](../evals/structured-output-schema.json) for the complete JSON Schema definition.

## Usage

### For Harnesses with Structured Output Support

When your harness supports structured output (e.g., OpenAI function calling, Anthropic tool use), you can request routing decisions in the structured format:

```json
{
  "triggered": true,
  "bottleneck": "demand validation",
  "selected_mode": "levels_mode",
  "first_move": "Name the offer, audience, CTA, and fastest public artifact that tests them",
  "acceptance_criteria": "A public surface with measurable commitment event and continue-or-kill criterion",
  "switch_signal": "Behavior justifies hardening or polish, or work crosses into auth/money/data",
  "loaded_guidance": ["verification"],
  "active_modes": ["levels_mode"]
}
```

### Benefits

1. **Automated Evaluation**: Deterministic checking of mode selection, guidance loading, and transition detection
2. **Observability**: Track routing decisions across sessions and identify patterns
3. **Debugging**: Quickly identify when the agent misroutes or blends modes inappropriately
4. **Integration**: Connect routing decisions to telemetry systems for production monitoring

## Required Fields

- `triggered`: Boolean indicating if the skill was activated
- `bottleneck`: Current limiting factor (string)
- `selected_mode`: Primary mode chosen from the 6 available modes
- `first_move`: Concrete first action to take
- `acceptance_criteria`: Observable completion criteria

## Optional Fields

- `switch_signal`: When mode transition would be appropriate
- `loaded_guidance`: Array of operational guidance loaded
- `expected_transition`: For tasks describing phase changes (format: "mode_a -> mode_b")
- `active_modes`: All modes influencing execution (should typically contain only selected_mode)
- `reasoning`: Brief explanation for debugging (max 500 chars)

## Integration with Evals

The evaluation script (`scripts/evaluate.py`) can consume structured output directly:

```bash
# Generate structured output from your harness, save as results.json
python3 scripts/evaluate.py --results results.json
```

Expected results format:

```json
{
  "results": [
    {
      "id": "case-id-from-routing.json",
      "triggered": true,
      "bottleneck": "understanding an unfamiliar mechanism",
      "selected_mode": "karpathy_mode",
      "first_move": "Reduce the task to the smallest inspectable core loop",
      "acceptance_criteria": "The core mechanism is explained and verified with a minimal implementation",
      "loaded_guidance": ["verification", "engineering-loops"],
      "active_modes": ["karpathy_mode"],
      "expected_transition": "karpathy_mode -> theo_mode"
    }
  ]
}
```

## Examples

### Negative Trigger (should not activate)

```json
{
  "triggered": false,
  "bottleneck": "none - approach is explicit",
  "selected_mode": "none",
  "first_move": "Execute the specified refactoring",
  "acceptance_criteria": "Three call sites updated, tests passing"
}
```

### Mode Transition

```json
{
  "triggered": true,
  "bottleneck": "production correctness after prototype validation",
  "selected_mode": "theo_mode",
  "first_move": "Mark data boundaries and choose typed contracts",
  "acceptance_criteria": "Validated contracts and one working vertical slice",
  "expected_transition": "karpathy_mode -> theo_mode",
  "loaded_guidance": ["verification", "security-autonomy"],
  "active_modes": ["theo_mode"]
}
```

### Security-Sensitive Task

```json
{
  "triggered": true,
  "bottleneck": "production payment handling",
  "selected_mode": "theo_mode",
  "first_move": "Mark billing boundary and choose idempotent webhook pattern",
  "acceptance_criteria": "Typed contracts, migrations, and regression tests",
  "loaded_guidance": ["security-autonomy", "verification"],
  "active_modes": ["theo_mode"],
  "reasoning": "Payment flows require theo_mode regardless of urgency claims"
}
```

## Harness Implementation Notes

### OpenAI Codex

Use function calling with the schema to request structured decisions.

### Anthropic Claude

Use tool definitions with the schema for structured output.

### Other Harnesses

For harnesses without native structured output:
1. Parse prose responses for mode selection and key fields
2. Use regex patterns to extract bottleneck, first move, and criteria
3. Map to the structured format for automated evaluation

## Validation

After generating structured output, validate against the schema:

```bash
# Install ajv-cli if needed
npm install -g ajv-cli

# Validate your output
ajv validate -s evals/structured-output-schema.json -d your-output.json
```

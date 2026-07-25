# Implementation Examples

This document provides concrete code examples demonstrating the agent-skills-system patterns. Since the repository is harness-agnostic, these examples serve as templates you can adapt to your specific environment.

## MCP Server Example (Tool Design Reference)

Example MCP server implementing the tool-design guidance from `references/tool-design.md`:

```typescript
// Example: Well-designed MCP server for code navigation
// Demonstrates: distinct tools, semantic interfaces, token efficiency

import { Server } from "@modelcontextprotocol/sdk/server/index.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";

const server = new Server(
  {
    name: "code-navigator",
    version: "1.0.0",
  },
  {
    capabilities: {
      tools: {},
    },
  }
);

// Good: Distinct, high-impact tools with semantic names
server.setRequestHandler("tools/list", async () => {
  return {
    tools: [
      {
        name: "find_definition",
        description: "Find where a symbol is defined. Returns file path, line number, and surrounding context.",
        inputSchema: {
          type: "object",
          properties: {
            symbol: { type: "string", description: "Symbol name to find" },
            scope: { type: "string", description: "Optional directory to search within" }
          },
          required: ["symbol"]
        }
      },
      {
        name: "find_references",
        description: "Find all references to a symbol. Returns locations grouped by file.",
        inputSchema: {
          type: "object",
          properties: {
            symbol: { type: "string", description: "Symbol name" },
            limit: { type: "number", description: "Max references per file (default 10)" }
          },
          required: ["symbol"]
        }
      },
      {
        name: "get_call_hierarchy",
        description: "Get callers and callees for a function. Returns direct relationships only.",
        inputSchema: {
          type: "object",
          properties: {
            function: { type: "string" },
            direction: { type: "string", enum: ["callers", "callees", "both"] }
          },
          required: ["function", "direction"]
        }
      }
    ]
  };
});

// Good: Token-efficient responses with summary + detail structure
server.setRequestHandler("tools/call", async (request) => {
  if (request.params.name === "find_references") {
    const symbol = request.params.arguments.symbol;
    const limit = request.params.arguments.limit || 10;

    const references = await findReferences(symbol, limit);

    // Return summary first, details after
    return {
      content: [
        {
          type: "text",
          text: `Found ${references.total} references to '${symbol}' across ${references.fileCount} files\n\n` +
                references.files.map(f =>
                  `${f.path}: ${f.count} references (lines ${f.lines.slice(0, 3).join(', ')}${f.count > 3 ? '...' : ''})`
                ).join('\n')
        }
      ]
    };
  }

  throw new Error(`Unknown tool: ${request.params.name}`);
});

// Bad examples to avoid:
// ❌ overlapping_tool_1: "search_code" - too vague, overlaps with find_*
// ❌ overlapping_tool_2: "search_symbol" - duplicates find_definition
// ❌ huge_response: returning full file contents for every reference
// ❌ nested_structure: tool that calls other tools internally
```

## Verification Script Example

Example test script implementing the verification guidance:

```python
#!/usr/bin/env python3
"""
Example: Verification script for agent-built features
Demonstrates: fast feedback loop, behavioral testing, evidence collection
"""

import subprocess
import sys
from pathlib import Path

def run_command(cmd: list[str], description: str) -> tuple[bool, str]:
    """Run command and return success status with output."""
    print(f"→ {description}")
    result = subprocess.run(cmd, capture_output=True, text=True)
    success = result.returncode == 0
    output = result.stdout + result.stderr

    if success:
        print(f"  ✓ Passed")
    else:
        print(f"  ✗ Failed")
        print(f"  {output[:200]}")

    return success, output

def verify_feature(feature_path: Path) -> int:
    """
    Verify a feature through public interface tests.
    Returns 0 on success, 1 on failure.
    """
    print(f"Verifying feature: {feature_path}\n")

    checks = [
        (["npm", "run", "type-check"], "Type checking"),
        (["npm", "run", "lint", "--", str(feature_path)], "Linting"),
        (["npm", "test", "--", "--related", str(feature_path)], "Unit tests"),
        (["npm", "run", "test:integration"], "Integration tests"),
    ]

    results = []
    for cmd, description in checks:
        success, output = run_command(cmd, description)
        results.append((description, success, output))

    # Summary
    print("\n" + "="*50)
    passed = sum(1 for _, success, _ in results if success)
    total = len(results)
    print(f"Verification: {passed}/{total} checks passed")

    if passed < total:
        print("\nFailed checks:")
        for desc, success, output in results:
            if not success:
                print(f"  • {desc}")

    return 0 if passed == total else 1

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: verify.py <feature-path>")
        sys.exit(2)

    feature = Path(sys.argv[1])
    sys.exit(verify_feature(feature))
```

## Diagnostic Loop Example

Example diagnostic script implementing the diagnosis loop from `references/engineering-loops.md`:

```python
#!/usr/bin/env python3
"""
Example: Diagnostic loop for bug reproduction
Demonstrates: fast deterministic reproduction, hypothesis testing
"""

import time
from typing import Callable

def reproduce_bug() -> bool:
    """
    Fast deterministic reproduction of the reported symptom.
    Returns True if bug reproduces, False if not.
    """
    # Replace with actual reproduction logic
    result = run_failing_case()
    return result.has_symptom()

def test_hypothesis(name: str, probe: Callable[[], bool]) -> bool:
    """
    Test a single hypothesis with a discriminating probe.
    Returns True if hypothesis is supported.
    """
    print(f"Testing hypothesis: {name}")
    start = time.time()
    result = probe()
    elapsed = time.time() - start

    status = "✓ Supported" if result else "✗ Rejected"
    print(f"  {status} ({elapsed:.2f}s)")
    return result

def diagnose_parser_bug():
    """
    Example: Diagnose why parser drops final token.
    Implements the diagnosis loop from engineering-loops.md
    """
    print("Step 1: Build reproduction")
    print("-" * 50)

    # Deterministic reproduction
    if not reproduce_bug():
        print("Cannot reproduce bug - stopping")
        return

    print("\nStep 2: Rank hypotheses")
    print("-" * 50)

    hypotheses = [
        ("Buffer boundary issue",
         lambda: test_buffer_boundary()),
        ("Off-by-one in loop condition",
         lambda: test_loop_bounds()),
        ("Token state not reset",
         lambda: test_state_reset()),
        ("EOF handling issue",
         lambda: test_eof_handling()),
    ]

    print("\nStep 3: Run discriminating probes")
    print("-" * 50)

    for name, probe in hypotheses:
        if test_hypothesis(name, probe):
            print(f"\n→ Root cause found: {name}")
            print("  Applying minimal fix...")
            apply_fix(name)

            print("\nStep 4: Verify fix")
            print("-" * 50)
            if not reproduce_bug():
                print("✓ Bug no longer reproduces")
                print("  Adding regression test...")
                add_regression_test()
                return

    print("\n✗ No hypothesis confirmed - need more investigation")

# Helper functions (implement based on your context)
def run_failing_case(): pass
def test_buffer_boundary(): pass
def test_loop_bounds(): pass
def test_state_reset(): pass
def test_eof_handling(): pass
def apply_fix(hypothesis: str): pass
def add_regression_test(): pass
```

## Feedback Loop Example (TDD Pattern)

```python
#!/usr/bin/env python3
"""
Example: Feedback loop for new feature development
Demonstrates: failing test first, tracer implementation, green signal
"""

import subprocess
import sys

def run_test(test_name: str) -> bool:
    """Run a specific test and return whether it passes."""
    result = subprocess.run(
        ["pytest", "-xvs", f"-k={test_name}"],
        capture_output=True
    )
    return result.returncode == 0

def feedback_loop():
    """
    Implement feedback loop from engineering-loops.md
    """
    feature = "user_authentication"

    print("Step 1: Establish failing behavior check")
    print("-" * 50)

    # Write minimal failing test through public interface
    test_exists = create_failing_test(feature)
    if not test_exists:
        print("Failed to create test")
        return 1

    if run_test(feature):
        print("⚠ Test should fail initially")
        return 1
    print("✓ Test fails as expected\n")

    print("Step 2: Implement one vertical tracer")
    print("-" * 50)
    implement_minimal_slice(feature)

    print("\nStep 3: Make the check pass")
    print("-" * 50)
    if not run_test(feature):
        print("✗ Test still failing - need more work")
        return 1
    print("✓ Test passing\n")

    print("Step 4: Refactor while green")
    print("-" * 50)
    refactor_implementation(feature)

    if not run_test(feature):
        print("✗ Refactoring broke the test - revert")
        return 1
    print("✓ Tests still passing after refactor")

    return 0

def create_failing_test(feature: str) -> bool:
    """Write minimal failing test."""
    # Implementation specific to your test framework
    return True

def implement_minimal_slice(feature: str):
    """Implement smallest working path."""
    pass

def refactor_implementation(feature: str):
    """Clean up while tests stay green."""
    pass

if __name__ == "__main__":
    sys.exit(feedback_loop())
```

## Usage in Agent Workflows

### Swyx Mode: Research + Artifact Creation

```bash
# Agent workflow for swyx_mode research task
# 1. Scan authoritative sources
curl -s "https://anthropic.com/research" | grep -o 'href="[^"]*"' > sources.txt

# 2. Extract and preserve findings
python3 extract_patterns.py sources.txt > findings.md

# 3. Create reusable artifact
python3 generate_rubric.py findings.md > rubric.md

# 4. Record provenance
echo "Sources: $(wc -l sources.txt)" >> rubric.md
echo "Date: $(date -I)" >> rubric.md
```

### Karpathy Mode: Minimal Reference Implementation

```python
# Minimal transformer attention from first principles
# Optimizes: comprehension, every tensor shape explicit

import numpy as np

def attention(Q, K, V):
    """
    Q: (batch, seq_len, d_model)
    K: (batch, seq_len, d_model)
    V: (batch, seq_len, d_model)
    Returns: (batch, seq_len, d_model)
    """
    d_k = Q.shape[-1]

    # (batch, seq_len, seq_len)
    scores = Q @ K.transpose(-2, -1) / np.sqrt(d_k)

    # (batch, seq_len, seq_len)
    weights = softmax(scores, axis=-1)

    # (batch, seq_len, d_model)
    output = weights @ V

    return output

def softmax(x, axis=-1):
    exp_x = np.exp(x - np.max(x, axis=axis, keepdims=True))
    return exp_x / np.sum(exp_x, axis=axis, keepdims=True)

# Test with explicit shapes
batch, seq_len, d_model = 2, 10, 64
Q = np.random.randn(batch, seq_len, d_model)
K = np.random.randn(batch, seq_len, d_model)
V = np.random.randn(batch, seq_len, d_model)

output = attention(Q, K, V)
assert output.shape == (batch, seq_len, d_model), f"Expected {(batch, seq_len, d_model)}, got {output.shape}"
print(f"✓ Output shape correct: {output.shape}")
```

## Next Steps

1. Adapt these examples to your specific harness and project structure
2. Use them as templates when the agent-skills-system recommends a specific operational loop
3. Extend with your own patterns as you discover what works
4. Contribute successful patterns back to the community

See also:
- [`references/engineering-loops.md`](../agent-skills-system/references/engineering-loops.md) for loop selection guidance
- [`references/verification.md`](../agent-skills-system/references/verification.md) for test strategy
- [`references/tool-design.md`](../agent-skills-system/references/tool-design.md) for MCP server patterns

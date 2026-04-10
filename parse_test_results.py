#!/usr/bin/env python3
"""
Maze Solver Game - Test Results Parser
Parses test log files and generates summary reports
Useful for CI/CD integration
"""

import os
import sys
import re
from pathlib import Path


class TestResultParser:
    def __init__(self, results_dir="test_results"):
        self.results_dir = Path(results_dir)
        self.results = {
            "unit": {"passed": 0, "failed": 0, "total": 0},
            "integration": {"passed": 0, "failed": 0, "total": 0},
            "performance": {"passed": 0, "failed": 0, "total": 0}
        }
        
    def parse_log_file(self, log_file, test_type):
        """Parse a single log file and extract test results"""
        if not log_file.exists():
            print(f"Warning: {log_file} not found")
            return
            
        with open(log_file, 'r', encoding='utf-8', errors='ignore') as f:
            content = f.read()
            
        # Look for test summary pattern
        # Example: "21 tests passed" and "0 tests failed"
        passed_match = re.search(r'(\d+)\s+tests?\s+passed', content, re.IGNORECASE)
        failed_match = re.search(r'(\d+)\s+tests?\s+failed', content, re.IGNORECASE)
        
        if passed_match:
            self.results[test_type]["passed"] = int(passed_match.group(1))
        if failed_match:
            self.results[test_type]["failed"] = int(failed_match.group(1))
            
        self.results[test_type]["total"] = (
            self.results[test_type]["passed"] + 
            self.results[test_type]["failed"]
        )
        
    def parse_all_logs(self):
        """Parse all test log files"""
        self.parse_log_file(self.results_dir / "unit_tests.log", "unit")
        self.parse_log_file(self.results_dir / "integration_tests.log", "integration")
        self.parse_log_file(self.results_dir / "performance_tests.log", "performance")
        
    def print_summary(self):
        """Print a formatted summary of test results"""
        print("=" * 60)
        print("MAZE SOLVER GAME - TEST RESULTS SUMMARY")
        print("=" * 60)
        print()
        
        total_passed = 0
        total_failed = 0
        total_tests = 0
        
        for test_type, results in self.results.items():
            print(f"{test_type.upper()} TESTS:")
            print(f"  Passed: {results['passed']}")
            print(f"  Failed: {results['failed']}")
            print(f"  Total:  {results['total']}")
            print()
            
            total_passed += results['passed']
            total_failed += results['failed']
            total_tests += results['total']
            
        print("-" * 60)
        print(f"OVERALL:")
        print(f"  Passed: {total_passed}")
        print(f"  Failed: {total_failed}")
        print(f"  Total:  {total_tests}")
        print()
        
        if total_failed == 0 and total_tests > 0:
            print("✓ ALL TESTS PASSED!")
            print("=" * 60)
            return 0
        elif total_tests == 0:
            print("⚠ NO TESTS FOUND")
            print("=" * 60)
            return 1
        else:
            print(f"✗ {total_failed} TEST(S) FAILED")
            print("=" * 60)
            return 1
            
    def generate_markdown_report(self, output_file="TEST_RESULTS.md"):
        """Generate a markdown report of test results"""
        total_passed = sum(r['passed'] for r in self.results.values())
        total_failed = sum(r['failed'] for r in self.results.values())
        total_tests = sum(r['total'] for r in self.results.values())
        
        with open(output_file, 'w') as f:
            f.write("# Test Results Report\n\n")
            f.write(f"**Date**: {self._get_timestamp()}\n\n")
            
            f.write("## Summary\n\n")
            f.write(f"- **Total Tests**: {total_tests}\n")
            f.write(f"- **Passed**: {total_passed} ✓\n")
            f.write(f"- **Failed**: {total_failed} ✗\n")
            f.write(f"- **Success Rate**: {self._calculate_success_rate(total_passed, total_tests)}%\n\n")
            
            f.write("## Detailed Results\n\n")
            
            for test_type, results in self.results.items():
                f.write(f"### {test_type.title()} Tests\n\n")
                f.write(f"| Metric | Count |\n")
                f.write(f"|--------|-------|\n")
                f.write(f"| Passed | {results['passed']} |\n")
                f.write(f"| Failed | {results['failed']} |\n")
                f.write(f"| Total  | {results['total']} |\n")
                f.write(f"| Success Rate | {self._calculate_success_rate(results['passed'], results['total'])}% |\n\n")
                
            if total_failed == 0 and total_tests > 0:
                f.write("## Status\n\n")
                f.write("✅ **ALL TESTS PASSED**\n")
            elif total_tests == 0:
                f.write("## Status\n\n")
                f.write("⚠️ **NO TESTS FOUND**\n")
            else:
                f.write("## Status\n\n")
                f.write(f"❌ **{total_failed} TEST(S) FAILED**\n")
                
        print(f"\nMarkdown report generated: {output_file}")
        
    def _calculate_success_rate(self, passed, total):
        """Calculate success rate percentage"""
        if total == 0:
            return 0
        return round((passed / total) * 100, 2)
        
    def _get_timestamp(self):
        """Get current timestamp"""
        from datetime import datetime
        return datetime.now().strftime("%Y-%m-%d %H:%M:%S")


def main():
    """Main entry point"""
    # Check if results directory exists
    results_dir = "test_results"
    if len(sys.argv) > 1:
        results_dir = sys.argv[1]
        
    if not Path(results_dir).exists():
        print(f"Error: Results directory '{results_dir}' not found")
        print("Please run the tests first using run_tests.bat")
        return 1
        
    # Parse test results
    parser = TestResultParser(results_dir)
    parser.parse_all_logs()
    
    # Print summary
    exit_code = parser.print_summary()
    
    # Generate markdown report
    parser.generate_markdown_report()
    
    return exit_code


if __name__ == "__main__":
    sys.exit(main())

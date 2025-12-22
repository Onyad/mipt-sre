package main

import (
	"fmt"
	"log"
	"os"
	"time"

	vegeta "github.com/tsenart/vegeta/v12/lib"
)

// RunTest запускает тест с несколькими целями
func RunTest(config TestConfig) TestResult {
	fmt.Printf("Running %s test: %d RPS for %v\n",
		config.TestType, config.RPS, config.Duration)

	targeter := NewTargeter(config.BaseURL).GenerateTargets()

	return executeTest(config, targeter, config.TestType)
}

// RunProgressiveTest запускает прогрессивный тест с несколькими целями
func RunProgressiveTest(config TestConfig, progConfig ProgressiveConfig) {
	fmt.Printf("Running progressive %s test to find breaking point...\n", config.TestType)

	targeter := NewTargeter(config.BaseURL).GenerateTargets()

	findBreakingPoint(config, progConfig, targeter, config.TestType)
}

// executeTest выполняет тест и возвращает результаты
func executeTest(config TestConfig, targeter vegeta.Targeter, testName string) TestResult {
	attacker := vegeta.NewAttacker(
		vegeta.Timeout(config.Timeout),
		vegeta.Workers(config.Workers),
		vegeta.MaxWorkers(config.MaxWorkers),
	)

	rate := vegeta.Rate{Freq: config.RPS, Per: time.Second}
	results := vegeta.Results{}
	metrics := vegeta.Metrics{}

	start := time.Now()
	for res := range attacker.Attack(targeter, rate, config.Duration, testName) {
		results = append(results, *res)
		metrics.Add(res)
	}
	metrics.Close()
	elapsed := time.Since(start)

	// Создаем результат
	result := TestResult{
		TestType:    config.TestType,
		Duration:    elapsed,
		Requests:    metrics.Requests,
		SuccessRate: metrics.Success * 100,
		Throughput:  metrics.Throughput,
		P95Latency:  metrics.Latencies.P95,
		P99Latency:  metrics.Latencies.P99,
		MeanLatency: metrics.Latencies.Mean,
		Passed:      metrics.Success >= 0.9,
	}

	// Печатаем результаты
	printTestResult(result)

	// Печатаем ошибки если есть
	printErrors(results)

	// Сохраняем результаты
	saveResults(results, testName)

	return result
}

// findBreakingPoint находит точку отказа системы
func findBreakingPoint(config TestConfig, progConfig ProgressiveConfig, targeter vegeta.Targeter, testName string) {
	breakingPoint := 0

	for rps := progConfig.StartRPS; rps <= progConfig.MaxRPS; rps += progConfig.StepRPS {
		fmt.Printf("Testing %d RPS...\n", rps)

		attacker := vegeta.NewAttacker(
			vegeta.Timeout(config.Timeout),
			vegeta.Workers(config.Workers),
			vegeta.MaxWorkers(config.MaxWorkers),
		)

		rate := vegeta.Rate{Freq: rps, Per: time.Second}
		var results vegeta.Results
		metrics := vegeta.Metrics{}

		for res := range attacker.Attack(targeter, rate, progConfig.StepDuration, fmt.Sprintf("progressive-%s-%d", testName, rps)) {
			results = append(results, *res)
			metrics.Add(res)
		}
		metrics.Close()

		errorRate := (1 - metrics.Success) * 100
		fmt.Printf("  Success: %.2f%%, Throughput: %.2f req/s, P95: %v, P99: %v, time: %s\n",
			metrics.Success*100, metrics.Throughput, metrics.Latencies.P95, metrics.Latencies.P99, time.Now().Format("15:04:05"))

		if errorRate >= progConfig.ErrorThreshold {
			fmt.Printf("🔴 Breaking point found at %d RPS (Error rate: %.2f%%)\n", rps, errorRate)
			breakingPoint = rps
			break
		}

		time.Sleep(progConfig.SleepBetween)
	}

	if breakingPoint == 0 {
		fmt.Printf("✅ System handled all RPS up to %d\n", progConfig.MaxRPS)
	} else {
		fmt.Printf("📊 Maximum stable RPS for %s: %d\n", testName, breakingPoint-progConfig.StepRPS)
	}
}

// printTestResult печатает результаты теста
func printTestResult(result TestResult) {
	fmt.Printf("\n=== %s Test Results ===\n", result.TestType)
	fmt.Printf("Duration: %v\n", result.Duration)
	fmt.Printf("Requests: %d\n", result.Requests)
	fmt.Printf("Success Rate: %.2f%%\n", result.SuccessRate)
	fmt.Printf("Throughput: %.2f req/s\n", result.Throughput)
	fmt.Printf("P95 Latency: %v\n", result.P95Latency)
	fmt.Printf("P99 Latency: %v\n", result.P99Latency)
	fmt.Printf("Mean Latency: %v\n", result.MeanLatency)

	if result.Passed {
		fmt.Printf("✅ TEST PASSED\n")
	} else {
		fmt.Printf("❌ TEST FAILED - Success rate below 90%%\n")
	}
}

// saveResults сохраняет результаты в файл
func saveResults(results vegeta.Results, testName string) {
	filename := fmt.Sprintf("%s_results_%s.bin", testName, time.Now().Format("20060102_150405"))
	file, err := os.Create(filename)
	if err != nil {
		log.Printf("Failed to save results: %v", err)
		return
	}
	defer file.Close()

	encoder := vegeta.NewEncoder(file)
	for _, res := range results {
		if err := encoder.Encode(&res); err != nil {
			log.Printf("Failed to encode result: %v", err)
		}
	}

	fmt.Printf("Results saved to: %s\n", filename)
}

// printErrors печатает уникальные ошибки в коротком формате
func printErrors(results vegeta.Results) {
	errorMap := make(map[string]bool)

	for _, res := range results {
		if res.Code >= 400 || res.Error != "" {
			// Создаем уникальный ключ для ошибки
			errorKey := fmt.Sprintf("%s %s %d", res.Method, res.URL, res.Code)
			if !errorMap[errorKey] {
				errorMap[errorKey] = true
				fmt.Printf("❌ ERROR: %s %s -> %d", res.Method, res.URL, res.Code)
				if res.Error != "" {
					fmt.Printf(" (%s)", res.Error)
				}
				fmt.Println()
			}
		}
	}

	if len(errorMap) > 0 {
		fmt.Printf("Total unique errors: %d\n", len(errorMap))
	}
}

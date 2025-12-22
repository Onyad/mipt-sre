package main

import "time"

// TestConfig содержит конфигурацию теста
type TestConfig struct {
	BaseURL    string
	TestType   string
	RPS        int
	Duration   time.Duration
	Workers    uint64
	MaxWorkers uint64
	Timeout    time.Duration
}

// TestResult содержит результаты теста
type TestResult struct {
	TestType    string
	Duration    time.Duration
	Requests    uint64
	SuccessRate float64
	Throughput  float64
	P95Latency  time.Duration
	P99Latency  time.Duration
	MeanLatency time.Duration
	Passed      bool
}

// ProgressiveConfig содержит конфигурацию прогрессивного теста
type ProgressiveConfig struct {
	StartRPS       int
	MaxRPS         int
	StepRPS        int
	StepDuration   time.Duration
	ErrorThreshold float64
	SleepBetween   time.Duration
}

// DefaultConfig возвращает конфигурацию по умолчанию
func DefaultConfig() TestConfig {
	return TestConfig{
		BaseURL:    "http://sre.timk.fans",
		Workers:    10,
		MaxWorkers: 100,
		Timeout:    30 * time.Second,
	}
}

// DefaultProgressiveConfig возвращает конфигурацию прогрессивного теста по умолчанию
func DefaultProgressiveConfig() ProgressiveConfig {
	return ProgressiveConfig{
		StartRPS:       110,
		MaxRPS:         500,
		StepRPS:        10,
		StepDuration:   120 * time.Second,
		ErrorThreshold: 10.0,
		SleepBetween:   2 * time.Second,
	}
}

package main

import (
	"fmt"
	"os"
	"time"
)

func main() {
	if len(os.Args) < 2 {
		printUsage()
		return
	}

	testType := os.Args[1]
	config := DefaultConfig()
	config.TestType = testType

	switch testType {
	case "light":
		if len(os.Args) < 3 {
			fmt.Println("Error: light test requires RPS parameter")
			os.Exit(1)
		}
		config.RPS = parseIntArg(os.Args[2])
		config.Duration = 2 * time.Second
		RunTest(config)

	case "heavy":
		if len(os.Args) < 3 {
			fmt.Println("Error: heavy test requires RPS parameter")
			os.Exit(1)
		}
		config.RPS = parseIntArg(os.Args[2])
		config.Duration = 2 * time.Minute
		RunTest(config)

	case "stress":
		if len(os.Args) < 3 {
			fmt.Println("Error: stress test requires RPS parameter")
			os.Exit(1)
		}
		config.RPS = parseIntArg(os.Args[2])
		config.Duration = 7 * time.Minute
		RunTest(config)

	case "progressive":
		progConfig := DefaultProgressiveConfig()
		RunProgressiveTest(config, progConfig)

	default:
		fmt.Println("Unknown test type. Use: light, heavy, stress, progressive")
		printUsage()
		os.Exit(1)
	}
}

func printUsage() {
	fmt.Println("Usage: go run main.go <test_type> [rps]")
	fmt.Println("test_type: light, heavy, stress, progressive")
	fmt.Println("rps: requests per second (for light/heavy/stress)")
	fmt.Println("")
	fmt.Println("All tests use mixed load (80% read, 20% write)")
	fmt.Println("")
	fmt.Println("Examples:")
	fmt.Println("  go run main.go light 10")
	fmt.Println("  go run main.go heavy 50")
	fmt.Println("  go run main.go stress 100")
	fmt.Println("  go run main.go progressive")
}

func parseIntArg(arg string) int {
	var val int
	fmt.Sscanf(arg, "%d", &val)
	return val
}

package main

import "C"
import (
	"log"
	"os"
	"runtime"
)

// Global channel to signal the core engine to stop
var stopChan chan struct{}

//export StartEngine
func StartEngine(configPath *C.char) C.int {
	path := C.GoString(configPath)
	
	// 1. Verify config file exists
	if _, err := os.Stat(path); os.IsNotExist(err) {
		log.Printf("[Go Engine] Error: Config file not found at %s", path)
		return 0
	}

	stopChan = make(chan struct{})
	log.Printf("[Go Engine] Starting ClashMeta core with config: %s", path)

	// 2. Run the engine inside a safe background routine
	go func() {
		// In production, you initialize Mihomo hub here:
		// hub.ParseAndApplyConfig(path)
		
		select {
		case <-stopChan:
			log.Println("[Go Engine] Engine background worker stopped.")
		}
	}()

	return 1 // Return 1 for Success
}

//export StopEngine
func StopEngine() C.int {
	if stopChan != nil {
		close(stopChan)
		log.Println("[Go Engine] ClashMeta core stopped successfully.")
		// Force Go garbage collector to free up phone memory immediately (saves battery!)
		runtime.GC() 
		return 1
	}
	return 0
}

func main() {
	// Main function is required for Go C-shared build, but left empty.
}
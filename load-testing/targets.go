package main

import (
	"encoding/json"
	"fmt"
	"math/rand"
	"net/http"
	"time"

	vegeta "github.com/tsenart/vegeta/v12/lib"
)

// Targeter создает различные типы запросов к API
type Targeter struct {
	baseURL string
	cityIDs []int
}

// NewTargeter создает новый targeter
func NewTargeter(baseURL string) *Targeter {
	return &Targeter{
		baseURL: baseURL,
		cityIDs: []int{1, 2, 3, 4, 5, 6, 7, 8, 9, 10},
	}
}

// GenerateTargets генерирует цели для Vegeta (mixed нагрузка)
func (t *Targeter) GenerateTargets() vegeta.Targeter {
	targets := make([]vegeta.Target, 100) // 100 целей в пуле

	for i := 0; i < 100; i++ {
		targets[i] = t.generateTarget()
	}

	return vegeta.NewStaticTargeter(targets...)
}

// generateTarget генерирует цель (mixed: 80% read, 20% write)
func (t *Targeter) generateTarget() vegeta.Target {
	// 80% read, 20% write
	if rand.Float32() < 0.8 {
		return t.generateReadTarget()
	}
	return t.generateWriteTarget()
}

// generateReadTarget генерирует read запросы
func (t *Targeter) generateReadTarget() vegeta.Target {
	endpoints := []string{
		"/Cities",
		"/Forecast",
		"/WeatherForecast",
	}

	// Выбираем случайный эндпоинт
	endpoint := endpoints[rand.Intn(len(endpoints))]

	// Для эндпоинтов с ID добавляем случайный ID
	if endpoint == "/Cities" && rand.Float32() < 0.9 {
		// 30% времени запрашиваем конкретный город
		cityID := t.cityIDs[rand.Intn(len(t.cityIDs))]
		endpoint = fmt.Sprintf("/Cities/%d", cityID)
	} else if endpoint == "/Forecast" && rand.Float32() < 0.9 {
		// 30% времени запрашиваем конкретный прогноз
		forecastID := rand.Intn(10) + 1
		endpoint = fmt.Sprintf("/Forecast/%d", forecastID)
	}

	return vegeta.Target{
		Method: "GET",
		URL:    t.baseURL + endpoint,
		Header: http.Header{
			"Content-Type": []string{"application/json"},
			"Accept":       []string{"application/json"},
		},
	}
}

// generateWriteTarget генерирует write запросы (PUT для обновления существующих записей)
func (t *Targeter) generateWriteTarget() vegeta.Target {
	var endpoint string
	var body []byte

	// 50% обновляем города, 50% обновляем прогнозы
	if rand.Float32() < 0.5 {
		// Обновляем существующий город
		cityID := t.cityIDs[rand.Intn(len(t.cityIDs))]
		endpoint = fmt.Sprintf("/Cities/%d", cityID)
		cityName := fmt.Sprintf("UpdatedCity_%d_%d", cityID, rand.Intn(1000))
		city := map[string]interface{}{
			"id":   cityID,
			"name": cityName,
		}
		body, _ = json.Marshal(city)
	} else {
		// Обновляем существующий прогноз
		forecastID := rand.Intn(10) + 1 // ID от 1 до 10
		endpoint = fmt.Sprintf("/Forecast/%d", forecastID)

		forecast := map[string]interface{}{
			"id":          forecastID,
			"cityId":      t.cityIDs[rand.Intn(len(t.cityIDs))],
			"dateTime":    time.Now().Unix(),
			"temperature": rand.Intn(40) - 10,
			"summary":     fmt.Sprintf("UpdatedWeather_%d", rand.Intn(100)),
		}
		body, _ = json.Marshal(forecast)
	}

	return vegeta.Target{
		Method: "PUT",
		URL:    t.baseURL + endpoint,
		Body:   body,
		Header: http.Header{
			"Content-Type": []string{"application/json"},
			"Accept":       []string{"application/json"},
		},
	}
}

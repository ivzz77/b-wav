package main

import (
	"context"
	"errors"
	"log/slog"
	"net"
	"net/http"
	"os"
	"os/signal"
	"time"

	lobbyservice "github.com/ivzz77/b-wav/lobby-service"
)

const SHUTDOWN_TIME = time.Second * 10

func main() {
	// log to stdout. Info covers lobby lifecycle events; set LOBBY_DEBUG (to anything) for a per-message trace
	level := slog.LevelInfo
	if os.Getenv("LOBBY_DEBUG") != "" {
		level = slog.LevelDebug
	}
	logger := slog.New(slog.NewTextHandler(os.Stdout, &slog.HandlerOptions{Level: level}))
	// make all calls use this one (could pass it as a param to server later)
	slog.SetDefault(logger)

	err := run()
	if err != nil {
		slog.Error("server ended with error", "err", err)
	}
}

// see coder/websocket for example code (looks like this code)
func run() error {
	if len(os.Args) < 2 {
		return errors.New("please provide an address to listen on as first argument")
	}
	if len(os.Args) < 3 {
		slog.Info("origin missing from arguments")
		slog.Info("include scheme, exclude path and port, e.g. \"wss://example.com\", otherwise client will (should) reject the challenge")
		return errors.New("please provide the origin of the server")
	}

	l, err := net.Listen("tcp", os.Args[1])
	if err != nil {
		return err
	}
	slog.Info("listening on", "addr", "wss://"+l.Addr().String(), "net", l.Addr().Network())
	// clients only sign challenges for the origin they connected to, so a mismatch here makes every login hang
	slog.Info("config", "origin", os.Args[2], "debug", slog.Default().Enabled(context.Background(), slog.LevelDebug))

	server := &http.Server{
		Handler: lobbyservice.NewLobbyServer(os.Args[2]),
	}

	errc := make(chan error, 1)
	go func() {
		errc <- server.Serve(l)
	}()

	sigs := make(chan os.Signal, 1)
	signal.Notify(sigs, os.Interrupt)
	select {
	case err := <-errc:
		slog.Warn("failed to serve", "err", err)
	case sig := <-sigs:
		slog.Info("terminating", "signal", sig)
	}

	ctx, cancel := context.WithTimeout(context.Background(), SHUTDOWN_TIME)
	defer cancel()

	return server.Shutdown(ctx)
}

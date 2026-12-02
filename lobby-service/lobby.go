package lobbyservice

type lobby struct {
	name string
}

func (l *lobby) Name() string {
	return l.name
}

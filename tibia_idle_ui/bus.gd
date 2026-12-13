extends Node
## Barramento global de eventos (autoload "Bus").
## Telas emitem pedidos (notificação, confirmação) sem conhecer quem os exibe.

## kind: "info", "success" ou "error"
signal toast(text: String, kind: String)
signal confirm_requested(text: String, on_yes: Callable)

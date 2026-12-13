extends Node2D

# code made by a friend for another game, credits to ToastyMagician (his name on discord)

@export var amplitud: float = 10.0
@export var velocidad: float = 2.0

var posicion_inicial: Vector2
var tiempo_transcurrido: float = 0.0

func _ready() -> void:
	posicion_inicial = position

func _process(delta: float) -> void:
	tiempo_transcurrido += delta * velocidad
	
	var desplazamiento_y = sin(tiempo_transcurrido) * amplitud
	
	position.y = posicion_inicial.y + desplazamiento_y

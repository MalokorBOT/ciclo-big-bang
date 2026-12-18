class_name StarData
extends Resource
## Dati di una stella. Unità: masse, luminosità e raggi solari; kelvin.

@export var display_name: String = "Stella"
@export var mass_solar: float = 1.0
## Luminosità a metà dell'era stabile.
@export var luminosity_solar: float = 1.0
@export var temperature_k: float = 5772.0
@export var radius_solar: float = 1.0
## Tipo di stella (StarCatalog.Kind) e dati che ne derivano.
@export var kind: int = 2
@export var color: Color = Color(1.0, 0.9, 0.65)
## Dimensione a schermo rispetto a una nana gialla.
@export var display_size: float = 1.0
## Radiazione dura a 1 UA, 0..1.
@export var radiation: float = 0.1
## Vero per nane bianche, stelle di neutroni e buchi neri: non collassano più.
@export var remnant: bool = false

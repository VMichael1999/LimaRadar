/// Estilos de Google Maps de la app, propios y cortos: apagan el ruido del mapa
/// base para que resalten los buses y los recorridos.
library;

const String lightMapStyle = '''
[
  {"elementType":"geometry","stylers":[{"color":"#F5F3F4"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#6B6470"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#FFFFFF"}]},
  {"featureType":"poi","elementType":"labels","stylers":[{"visibility":"off"}]},
  {"featureType":"poi.park","elementType":"geometry","stylers":[{"color":"#D3ECCB"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#FFFFFF"}]},
  {"featureType":"road","elementType":"labels.icon","stylers":[{"visibility":"off"}]},
  {"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#E3DCE2"}]},
  {"featureType":"transit","stylers":[{"visibility":"off"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#BFDDEE"}]}
]
''';

const String darkMapStyle = '''
[
  {"elementType":"geometry","stylers":[{"color":"#1B1F2A"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#A7ADBC"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#12151D"}]},
  {"featureType":"poi","elementType":"labels","stylers":[{"visibility":"off"}]},
  {"featureType":"poi.park","elementType":"geometry","stylers":[{"color":"#1C3329"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#2D3342"}]},
  {"featureType":"road","elementType":"labels.icon","stylers":[{"visibility":"off"}]},
  {"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#3C4458"}]},
  {"featureType":"transit","stylers":[{"visibility":"off"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#0F1A28"}]}
]
''';

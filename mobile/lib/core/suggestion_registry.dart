class ConditionRegistry {
  static const ConditionRegistry instance = ConditionRegistry._();
  const ConditionRegistry._();

  static const _messages = <String, String>{
    'SOIL_DRY': 'Soil moisture is low — consider watering.',
    'SOIL_WET': 'Soil is too wet — allow it to dry before watering.',
    'TEMP_LOW': 'Temperature is too low — move the plant to a warmer spot.',
    'TEMP_HIGH': 'Temperature is too high — move the plant to a cooler spot.',
    'HUMIDITY_LOW': 'Humidity is too low — consider misting or a humidifier.',
    'HUMIDITY_HIGH': 'Humidity is too high — improve ventilation.',
    'LIGHT_LOW': 'Light level is insufficient — move to a brighter location.',
    'LIGHT_HIGH': 'Too much direct light — consider shade.',
    'PH_LOW': 'Soil pH is too acidic — consider pH adjustment.',
    'PH_HIGH': 'Soil pH is too alkaline — consider pH adjustment.',
  };

  String? resolve(String conditionCode) => _messages[conditionCode];
}

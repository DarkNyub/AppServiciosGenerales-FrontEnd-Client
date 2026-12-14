/// Utilidad global para formatear montos en pesos con separador de miles (ej: $65.000).
class CurrencyFormatter {
  /// Convierte un número (int o double) en formato moneda con puntos de miles.
  static String format(num valor) {
    final entero = valor.round().toString();
    final conPuntos = entero.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    return '\$$conPuntos';
  }
}

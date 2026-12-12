import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yirfo_health_queue/core/network/failure_mapper.dart';

void main() {
  test('maps the backend validation envelope to French field errors', () {
    final request = RequestOptions(path: '/auth/register');
    final failure = mapDioFailure(
      DioException(
        requestOptions: request,
        response: Response<Map<String, dynamic>>(
          requestOptions: request,
          statusCode: 422,
          data: {
            'error': {
              'code': 'VALIDATION_ERROR',
              'message': 'Invalid request data',
              'details': [
                {
                  'field': 'body.email',
                  'message': 'Enter a valid email address',
                },
              ],
            },
          },
        ),
      ),
    );

    expect(failure.message, 'Vérifiez les informations saisies.');
    expect(failure.fieldErrors['email'], 'Adresse e-mail invalide.');
  });
}

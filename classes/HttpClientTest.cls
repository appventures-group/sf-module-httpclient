/**
 * @description Test class for HttpClient abstract class
 *              Tests all protected methods using a concrete test implementation
 */
@IsTest
private class HttpClientTest {
  /**
   * @description Concrete test implementation of HttpClient for testing
   */
  private class TestHttpClient extends HttpClient {
    private Map<String, String> mockCredentials;
    private String mockBaseUrl;
    private Map<String, String> mockAdditionalHeaders;

    public TestHttpClient(Map<String, String> credentials, String baseUrl) {
      this.mockCredentials = credentials;
      this.mockBaseUrl = baseUrl;
      this.mockAdditionalHeaders = new Map<String, String>();
    }

    public TestHttpClient(
      Map<String, String> credentials,
      String baseUrl,
      Map<String, String> additionalHeaders
    ) {
      this.mockCredentials = credentials;
      this.mockBaseUrl = baseUrl;
      this.mockAdditionalHeaders = additionalHeaders;
    }

    protected override String getBaseUrl() {
      return this.mockBaseUrl;
    }

    protected override void setAuthentication(HttpRequest request) {
      if (mockCredentials != null && mockCredentials.containsKey('token')) {
        request.setHeader(
          'Authorization',
          'Bearer ' + mockCredentials.get('token')
        );
      }
    }

    // Expose protected methods for testing
    public Object testInvoke(
      String method,
      String pathTemplate,
      Map<String, String> pathParameters,
      Map<String, String> queryParameters,
      Object requestBody,
      Integer timeOutInMs,
      Type responseType
    ) {
      return this.invoke(
        method,
        pathTemplate,
        pathParameters,
        queryParameters,
        requestBody,
        timeOutInMs,
        responseType
      );
    }

    public Blob testInvokeForBlob(
      String method,
      String pathTemplate,
      Map<String, String> pathParameters,
      Map<String, String> queryParameters,
      Object requestBody,
      Integer timeOutInMs
    ) {
      return this.invokeForBlob(
        method,
        pathTemplate,
        pathParameters,
        queryParameters,
        requestBody,
        timeOutInMs
      );
    }

    public Object testParseJsonWithFiltering(
      String jsonResponse,
      Type responseType
    ) {
      return this.parseJsonWithFiltering(jsonResponse, responseType);
    }

    public void testBuildFilteredJson(JSONParser parser, JSONGenerator gen) {
      this.buildFilteredJson(parser, gen);
    }

    public void testHandleErrorResponse(HttpResponse response) {
      this.handleErrorResponse(response);
    }

    public String testTransformReservedKeywordsOutbound(String jsonString) {
      return this.sanitizeRequestBody(jsonString);
    }
  }

  /**
   * @description Test client that uses default getAdditionalHeaders() method
   */
  private class TestHttpClientWithDefaults extends HttpClient {
    private Map<String, String> mockCredentials;
    private String mockBaseUrl;

    public TestHttpClientWithDefaults(
      Map<String, String> credentials,
      String baseUrl
    ) {
      this.mockCredentials = credentials;
      this.mockBaseUrl = baseUrl;
    }

    protected override String getBaseUrl() {
      return this.mockBaseUrl;
    }

    protected override void setAuthentication(HttpRequest request) {
      if (mockCredentials != null && mockCredentials.containsKey('token')) {
        request.setHeader(
          'Authorization',
          'Bearer ' + mockCredentials.get('token')
        );
      }
    }

    // Note: NOT overriding getAdditionalHeaders() to test the default implementation

    // Expose protected methods for testing
    public Object testInvoke(
      String method,
      String pathTemplate,
      Map<String, String> pathParameters,
      Map<String, String> queryParameters,
      Object requestBody,
      Integer timeOutInMs,
      Type responseType
    ) {
      return this.invoke(
        method,
        pathTemplate,
        pathParameters,
        queryParameters,
        requestBody,
        timeOutInMs,
        responseType
      );
    }
  }

  /**
   * @description Test client for testing virtual methods directly
   */
  private class TestHttpClientForVirtualMethods extends HttpClient {
    protected override String getBaseUrl() {
      return 'https://api.example.com';
    }

    protected override void setAuthentication(HttpRequest request) {
      // No authentication for this test class
    }
  }

  /**
   * @description Mock HTTP callout class for testing
   */
  private class MockHttpResponse implements HttpCalloutMock {
    private Integer statusCode;
    private String responseBody;
    private Map<String, String> headers;

    public MockHttpResponse(Integer statusCode, String responseBody) {
      this.statusCode = statusCode;
      this.responseBody = responseBody;
      this.headers = new Map<String, String>();
    }

    public MockHttpResponse(
      Integer statusCode,
      String responseBody,
      Map<String, String> headers
    ) {
      this.statusCode = statusCode;
      this.responseBody = responseBody;
      this.headers = headers;
    }

    public HTTPResponse respond(HTTPRequest request) {
      HttpResponse response = new HttpResponse();
      response.setStatusCode(statusCode);
      response.setBody(responseBody);

      // Set headers if provided
      for (String headerKey : headers.keySet()) {
        response.setHeader(headerKey, headers.get(headerKey));
      }

      return response;
    }
  }

  /**
   * @description Mock HTTP callout class that captures request body for testing
   */
  private class MockHttpResponseWithRequestCapture implements HttpCalloutMock {
    private Integer statusCode;
    private String responseBody;
    private Map<String, String> headers;
    private String capturedRequestBody;

    public MockHttpResponseWithRequestCapture(
      Integer statusCode,
      String responseBody
    ) {
      this.statusCode = statusCode;
      this.responseBody = responseBody;
      this.headers = new Map<String, String>();
    }

    public MockHttpResponseWithRequestCapture(
      Integer statusCode,
      String responseBody,
      Map<String, String> headers
    ) {
      this.statusCode = statusCode;
      this.responseBody = responseBody;
      this.headers = headers;
    }

    public HTTPResponse respond(HTTPRequest request) {
      // Capture the request body for verification
      this.capturedRequestBody = request.getBody();

      HttpResponse response = new HttpResponse();
      response.setStatusCode(statusCode);
      response.setBody(responseBody);

      // Set headers if provided
      if (headers != null) {
        for (String key : headers.keySet()) {
          response.setHeader(key, headers.get(key));
        }
      }

      return response;
    }

    public String getCapturedRequestBody() {
      return capturedRequestBody;
    }
  }

  /**
   * @description Test response type for deserialization
   */
  public class TestResponse {
    public String message;
    public Integer code;
    public Boolean success;
    public TestNestedObject nested;
    public String end_x; // Testing reserved keyword replacement
  }

  public class TestNestedObject {
    public String name;
    public String value;
  }

  // ============================================================
  // invoke() Method Tests
  // ============================================================

  @IsTest
  static void testInvoke_Success_GET() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(
        200,
        '{"message": "success", "code": 200, "success": true}'
      )
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'GET',
      'test/endpoint',
      null,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals('success', response.message, 'Message should match');
    System.assertEquals(200, response.code, 'Code should match');
    System.assertEquals(true, response.success, 'Success should be true');
  }

  @IsTest
  static void testInvoke_Success_POST_WithBody() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Map<String, Object> requestBody = new Map<String, Object>{
      'name' => 'test',
      'value' => 'data'
    };

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "created", "code": 201}')
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'POST',
      'test/endpoint',
      null,
      null,
      requestBody,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals('created', response.message, 'Message should match');
    System.assertEquals(201, response.code, 'Code should match');
  }

  @IsTest
  static void testInvoke_WithPathParameters() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Map<String, String> pathParams = new Map<String, String>{
      'id' => '123',
      'name' => 'test-resource'
    };

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "found", "code": 200}')
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'GET',
      'test/{id}/resource/{+name}',
      pathParams,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals('found', response.message, 'Message should match');
  }

  @IsTest
  static void testInvoke_WithQueryParameters() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Map<String, String> queryParams = new Map<String, String>{
      'filter' => 'active',
      'limit' => '10',
      'special chars' => 'test value'
    };

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "filtered", "code": 200}')
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'GET',
      'test/endpoint',
      null,
      queryParams,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals('filtered', response.message, 'Message should match');
  }

  @IsTest
  static void testInvoke_WithAdditionalHeaders() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    Map<String, String> additionalHeaders = new Map<String, String>{
      'X-Custom-Header' => 'custom-value',
      'X-Request-ID' => '12345'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com',
      additionalHeaders
    );

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "success", "code": 200}')
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'GET',
      'test/endpoint',
      null,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals('success', response.message, 'Message should match');
  }

  @IsTest
  static void testInvoke_EmptyResponseBody_ReturnsNull() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Test.setMock(HttpCalloutMock.class, new MockHttpResponse(200, ''));

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'DELETE',
      'test/endpoint',
      null,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertEquals(
      null,
      response,
      'Response should be null for empty response body'
    );
  }

  @IsTest
  static void testInvoke_Accepts201StatusCode() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(201, '{"message":"created","code":201}')
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'POST',
      'test/endpoint',
      null,
      null,
      new Map<String, String>{ 'data' => 'test' },
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals(
      'created',
      response.message,
      'Should accept 201 Created status'
    );
    System.assertEquals(201, response.code, 'Code should match');
  }

  @IsTest
  static void testInvoke_Accepts202StatusCode() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(202, '{"message":"accepted","code":202}')
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'POST',
      'test/endpoint',
      null,
      null,
      new Map<String, String>{ 'data' => 'test' },
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals(
      'accepted',
      response.message,
      'Should accept 202 Accepted status'
    );
    System.assertEquals(202, response.code, 'Code should match');
  }

  @IsTest
  static void testInvoke_Accepts204NoContent() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Test.setMock(HttpCalloutMock.class, new MockHttpResponse(204, ''));

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'DELETE',
      'test/endpoint',
      null,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertEquals(
      null,
      response,
      'Should return null for empty 204 response'
    );
  }

  // ============================================================
  // parseJsonWithFiltering() Method Tests
  // ============================================================

  @IsTest
  static void testParseJsonWithFiltering_Success() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    String jsonResponse = '{"message": "success", "code": 200, "success": true, "nested": {"name": "test", "value": "data"}}';

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testParseJsonWithFiltering(
      jsonResponse,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals('success', response.message, 'Message should match');
    System.assertEquals(200, response.code, 'Code should match');
    System.assertEquals(true, response.success, 'Success should be true');
    System.assertNotEquals(
      null,
      response.nested,
      'Nested object should not be null'
    );
    System.assertEquals(
      'test',
      response.nested.name,
      'Nested name should match'
    );
    System.assertEquals(
      'data',
      response.nested.value,
      'Nested value should match'
    );
  }

  @IsTest
  static void testParseJsonWithFiltering_ReservedKeywords() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    String jsonResponse = '{"message": "success", "end": "reserved_keyword_value"}';

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testParseJsonWithFiltering(
      jsonResponse,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals('success', response.message, 'Message should match');
    System.assertEquals(
      'reserved_keyword_value',
      response.end_x,
      'Reserved keyword should be replaced with _x suffix'
    );
  }

  @IsTest
  static void testParseJsonWithFiltering_ImageFiltering() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    // JSON with 'image' field that should be filtered out
    // 'imageUrl' is NOT filtered since it's not likely to contain base64 data
    String jsonResponse = '{"message": "success", "image": {"data": "base64data"}, "code": 200}';

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testParseJsonWithFiltering(
      jsonResponse,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals('success', response.message, 'Message should match');
    System.assertEquals(200, response.code, 'Code should match');
    // The 'image' field should be filtered out during parsing
  }

  @IsTest
  static void testParseJsonWithFiltering_EmptyJson() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testParseJsonWithFiltering(
      '',
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertEquals(
      null,
      response,
      'Response should be null for empty JSON'
    );
  }

  @IsTest
  static void testParseJsonWithFiltering_NullJson() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testParseJsonWithFiltering(
      null,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertEquals(
      null,
      response,
      'Response should be null for null JSON'
    );
  }

  // ============================================================
  // handleErrorResponse() Method Tests
  // ============================================================

  @IsTest
  static void testHandleErrorResponse_400_BadRequest() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    HttpResponse errorResponse = new HttpResponse();
    errorResponse.setStatusCode(400);
    errorResponse.setStatus('Bad Request');
    errorResponse.setBody(
      '{"error": {"message": "Invalid request parameters"}}'
    );

    // When/Then
    Test.startTest();
    try {
      client.testHandleErrorResponse(errorResponse);
      System.assert(false, 'Should throw HttpClientException');
    } catch (HttpClientException e) {
      System.assert(
        e.getMessage().contains(System.Label.HTTP_ClientError),
        'Exception message should contain Custom Label'
      );
      System.assert(
        e.getMessage().contains('400'),
        'Exception message should contain status code'
      );
      System.assert(
        e.getMessage().contains('Invalid request parameters'),
        'Exception message should contain error details'
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testHandleErrorResponse_401_Unauthorized() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    HttpResponse errorResponse = new HttpResponse();
    errorResponse.setStatusCode(401);
    errorResponse.setStatus('Unauthorized');
    errorResponse.setBody('{"error": {"message": "Authentication failed"}}');

    // When/Then
    Test.startTest();
    try {
      client.testHandleErrorResponse(errorResponse);
      System.assert(false, 'Should throw HttpClientException');
    } catch (HttpClientException e) {
      System.assert(
        e.getMessage().contains(System.Label.HTTP_AuthenticationFailed),
        'Exception message should contain Custom Label'
      );
      System.assert(
        e.getMessage().contains('Authentication failed'),
        'Exception message should contain error details'
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testHandleErrorResponse_403_Forbidden() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    HttpResponse errorResponse = new HttpResponse();
    errorResponse.setStatusCode(403);
    errorResponse.setStatus('Forbidden');
    errorResponse.setBody('{"error": {"message": "Insufficient permissions"}}');

    // When/Then
    Test.startTest();
    try {
      client.testHandleErrorResponse(errorResponse);
      System.assert(false, 'Should throw HttpClientException');
    } catch (HttpClientException e) {
      System.assert(
        e.getMessage().contains('Authorization failed'),
        'Exception message should contain authorization error'
      );
      System.assert(
        e.getMessage().contains('Insufficient permissions'),
        'Exception message should contain specific error'
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testHandleErrorResponse_404_NotFound() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    HttpResponse errorResponse = new HttpResponse();
    errorResponse.setStatusCode(404);
    errorResponse.setStatus('Not Found');
    errorResponse.setBody('{"error": {"message": "Resource not found"}}');

    // When/Then
    Test.startTest();
    try {
      client.testHandleErrorResponse(errorResponse);
      System.assert(false, 'Should throw HttpClientException');
    } catch (HttpClientException e) {
      System.assert(
        e.getMessage().contains('Resource not found'),
        'Exception message should contain not found error'
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testHandleErrorResponse_429_RateLimit() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    HttpResponse errorResponse = new HttpResponse();
    errorResponse.setStatusCode(429);
    errorResponse.setStatus('Too Many Requests');
    errorResponse.setBody('{"error": {"message": "Rate limit exceeded"}}');

    // When/Then
    Test.startTest();
    try {
      client.testHandleErrorResponse(errorResponse);
      System.assert(false, 'Should throw HttpClientException');
    } catch (HttpClientException e) {
      System.assert(
        e.getMessage().contains('Rate limit exceeded'),
        'Exception message should contain rate limit error'
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testHandleErrorResponse_500_ServerError() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    HttpResponse errorResponse = new HttpResponse();
    errorResponse.setStatusCode(500);
    errorResponse.setStatus('Internal Server Error');
    errorResponse.setBody('{"error": {"message": "Internal server error"}}');

    // When/Then
    Test.startTest();
    try {
      client.testHandleErrorResponse(errorResponse);
      System.assert(false, 'Should throw HttpClientException');
    } catch (HttpClientException e) {
      System.assert(
        e.getMessage().contains('Server error'),
        'Exception message should contain server error'
      );
      System.assert(
        e.getMessage().contains('Internal server error'),
        'Exception message should contain specific error'
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testHandleErrorResponse_EmptyResponseBody() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    HttpResponse errorResponse = new HttpResponse();
    errorResponse.setStatusCode(500);
    errorResponse.setStatus('Internal Server Error');
    errorResponse.setBody('');

    // When/Then
    Test.startTest();
    try {
      client.testHandleErrorResponse(errorResponse);
      System.assert(false, 'Should throw HttpClientException');
    } catch (HttpClientException e) {
      System.assert(
        e.getMessage().contains('500'),
        'Exception message should contain status code'
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testHandleErrorResponse_WithDetails() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    HttpResponse errorResponse = new HttpResponse();
    errorResponse.setStatusCode(400);
    errorResponse.setStatus('Bad Request');
    errorResponse.setBody(
      '{"error": {"message": "Validation failed", "details": [{"field": "name", "issue": "required"}]}}'
    );

    // When/Then
    Test.startTest();
    try {
      client.testHandleErrorResponse(errorResponse);
      System.assert(false, 'Should throw HttpClientException');
    } catch (HttpClientException e) {
      System.assert(
        e.getMessage().contains('Validation failed'),
        'Exception message should contain main error'
      );
      System.assert(
        e.getMessage().contains('Details:'),
        'Exception message should contain details'
      );
    }
    Test.stopTest();
  }

  // ============================================================
  // buildFilteredJson() Method Tests
  // ============================================================

  @IsTest
  static void testBuildFilteredJson_ReservedKeywords() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    String jsonInput = '{"message": "test", "end": "value", "class": "reserved"}';
    JSONParser parser = JSON.createParser(jsonInput);
    parser.nextToken(); // Move to first token

    JSONGenerator gen = JSON.createGenerator(false);

    // When
    Test.startTest();
    client.testBuildFilteredJson(parser, gen);
    Test.stopTest();

    // Then
    String result = gen.getAsString();
    System.assert(
      result.contains('"end_x"'),
      'Reserved keyword "end" should be replaced with "end_x"'
    );
    System.assert(
      result.contains('"class_x"'),
      'Reserved keyword "class" should be replaced with "class_x"'
    );
    System.assert(
      !result.contains('"end":'),
      'Original reserved keyword should not exist'
    );
  }

  @IsTest
  static void testBuildFilteredJson_ImageFiltering() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    // Only 'image' and image data fields (imageData, imageBase64, image_data, image_base64) are filtered
    // imageUrl and other image-prefixed fields are NOT filtered
    String jsonInput = '{"message": "test", "image": {"data": "base64"}, "imageUrl": "http://example.com", "otherField": "keep"}';
    JSONParser parser = JSON.createParser(jsonInput);
    parser.nextToken(); // Move to first token

    JSONGenerator gen = JSON.createGenerator(false);

    // When
    Test.startTest();
    client.testBuildFilteredJson(parser, gen);
    Test.stopTest();

    // Then
    String result = gen.getAsString();
    System.assert(
      !result.contains('"image"'),
      'Image field should be filtered out'
    );
    // imageUrl is NOT filtered since it's not likely to contain base64 data
    System.assert(
      result.contains('"imageUrl"'),
      'imageUrl should NOT be filtered (it is a URL, not base64 data)'
    );
    System.assert(
      result.contains('"message"'),
      'Non-image fields should be kept'
    );
    System.assert(
      result.contains('"otherField"'),
      'Non-image fields should be kept'
    );
  }

  // ============================================================
  // transformReservedKeywordsOutbound() Method Tests
  // ============================================================

  @IsTest
  static void testTransformReservedKeywordsOutbound_Success() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    String jsonInput = '{"message": "test", "end_x": "value", "class_x": "reserved", "normal": "field"}';

    // When
    Test.startTest();
    String result = client.testTransformReservedKeywordsOutbound(jsonInput);
    Test.stopTest();

    // Then
    System.assert(
      result.contains('"end"'),
      'Reserved keyword "end_x" should be transformed to "end"'
    );
    System.assert(
      result.contains('"class"'),
      'Reserved keyword "class_x" should be transformed to "class"'
    );
    System.assert(
      !result.contains('"end_x"'),
      'Original reserved keyword with _x should not exist'
    );
    System.assert(
      !result.contains('"class_x"'),
      'Original reserved keyword with _x should not exist'
    );
    System.assert(
      result.contains('"normal"'),
      'Non-reserved fields should remain unchanged'
    );
    System.assert(
      result.contains('"message"'),
      'Non-reserved fields should remain unchanged'
    );
  }

  @IsTest
  static void testTransformReservedKeywordsOutbound_NestedObjects() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    String jsonInput = '{"outer": {"end_x": "nested_value", "inner": {"class_x": "deep_nested"}}, "array_x": "should_transform"}';

    // When
    Test.startTest();
    String result = client.testTransformReservedKeywordsOutbound(jsonInput);
    Test.stopTest();

    // Then
    System.assert(
      result.contains('"end":'),
      'Nested reserved keyword should be transformed'
    );
    System.assert(
      result.contains('"class":'),
      'Deep nested reserved keyword should be transformed'
    );
    System.assert(
      result.contains('"array":'),
      'Array reserved keyword should be transformed'
    );
    System.assert(!result.contains('"end_x"'), 'No _x suffixes should remain');
    System.assert(
      !result.contains('"class_x"'),
      'No _x suffixes should remain'
    );
    System.assert(
      !result.contains('"array_x"'),
      'No _x suffixes should remain'
    );
    System.assert(
      result.contains('"outer"'),
      'Non-reserved fields should remain unchanged'
    );
    System.assert(
      result.contains('"inner"'),
      'Non-reserved fields should remain unchanged'
    );
  }

  @IsTest
  static void testTransformReservedKeywordsOutbound_Arrays() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    String jsonInput = '{"items": [{"end_x": "value1"}, {"class_x": "value2"}], "list_x": ["item1", "item2"]}';

    // When
    Test.startTest();
    String result = client.testTransformReservedKeywordsOutbound(jsonInput);
    Test.stopTest();

    // Then
    System.assert(
      result.contains('"end":'),
      'Reserved keyword in array element should be transformed'
    );
    System.assert(
      result.contains('"class":'),
      'Reserved keyword in array element should be transformed'
    );
    System.assert(
      result.contains('"list":'),
      'Reserved keyword for array field should be transformed'
    );
    System.assert(
      !result.contains('_x'),
      'No _x suffixes should remain in the entire JSON'
    );
    System.assert(
      result.contains('"items"'),
      'Non-reserved array field should remain unchanged'
    );
  }

  @IsTest
  static void testTransformReservedKeywordsOutbound_NonReservedWithSuffix() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    String jsonInput = '{"custom_x": "should_not_change", "normal_field_x": "keep_suffix", "end_x": "should_change"}';

    // When
    Test.startTest();
    String result = client.testTransformReservedKeywordsOutbound(jsonInput);
    Test.stopTest();

    // Then
    System.assert(
      result.contains('"custom_x":'),
      'Non-reserved field with _x suffix should remain unchanged'
    );
    System.assert(
      result.contains('"normal_field_x":'),
      'Non-reserved field with _x suffix should remain unchanged'
    );
    System.assert(
      result.contains('"end":'),
      'Reserved keyword should be transformed'
    );
    System.assert(
      !result.contains('"end_x"'),
      'Reserved keyword _x suffix should be removed'
    );
    System.assertEquals(
      3,
      result.split('_x').size(),
      'Two non-reserved _x suffixes should remain (3 parts when split)'
    );
  }

  @IsTest
  static void testTransformReservedKeywordsOutbound_EmptyJson() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    // When
    Test.startTest();
    String result = client.testTransformReservedKeywordsOutbound('');
    Test.stopTest();

    // Then
    System.assertEquals('', result, 'Empty string should return empty string');
  }

  @IsTest
  static void testTransformReservedKeywordsOutbound_NullJson() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    // When
    Test.startTest();
    String result = client.testTransformReservedKeywordsOutbound(null);
    Test.stopTest();

    // Then
    System.assertEquals(null, result, 'Null input should return null');
  }

  @IsTest
  static void testTransformReservedKeywordsOutbound_OnlyReservedKeywords() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    String jsonInput = '{"end_x": "value1", "class_x": "value2", "if_x": "value3", "for_x": "value4"}';

    // When
    Test.startTest();
    String result = client.testTransformReservedKeywordsOutbound(jsonInput);
    Test.stopTest();

    // Then
    System.assert(
      result.contains('"end":'),
      'All reserved keywords should be transformed'
    );
    System.assert(
      result.contains('"class":'),
      'All reserved keywords should be transformed'
    );
    System.assert(
      result.contains('"if":'),
      'All reserved keywords should be transformed'
    );
    System.assert(
      result.contains('"for":'),
      'All reserved keywords should be transformed'
    );
    System.assert(!result.contains('_x'), 'No _x suffixes should remain');
  }

  @IsTest
  static void testTransformReservedKeywordsOutbound_MixedDataTypes() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    String jsonInput = '{"end_x": 123, "class_x": true, "if_x": null, "for_x": 45.67, "normal": "string"}';

    // When
    Test.startTest();
    String result = client.testTransformReservedKeywordsOutbound(jsonInput);
    Test.stopTest();

    // Then
    System.assert(
      result.contains('"end":123'),
      'Integer values should be preserved'
    );
    System.assert(
      result.contains('"class":true'),
      'Boolean values should be preserved'
    );
    System.assert(!result.contains('"if"'), 'Null values should be removed');
    System.assert(
      result.contains('"for":45.67'),
      'Decimal values should be preserved'
    );
    System.assert(
      result.contains('"normal":"string"'),
      'String values should be preserved'
    );
    System.assert(!result.contains('_x'), 'No _x suffixes should remain');
  }

  // ============================================================
  // Credential Handling Edge Cases Tests
  // ============================================================

  @IsTest
  static void testInvoke_EmptyCredentials() {
    // Given
    Map<String, String> emptyCredentials = new Map<String, String>();
    TestHttpClient client = new TestHttpClient(
      emptyCredentials,
      'https://api.example.com'
    );

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "success"}')
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'GET',
      'test/endpoint',
      null,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(
      null,
      response,
      'Response should not be null even with empty credentials'
    );
    System.assertEquals('success', response.message, 'Message should match');
  }

  @IsTest
  static void testInvoke_NullCredentials() {
    // Given - Create a client that returns null credentials
    TestHttpClient client = new TestHttpClient(null, 'https://api.example.com');

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "success"}')
    );

    // When - The new setAuthentication method should handle null gracefully
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'GET',
      'test/endpoint',
      null,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then - Should succeed with null credentials (no auth header set)
    System.assertNotEquals(
      null,
      response,
      'Response should not be null even with null credentials'
    );
    System.assertEquals('success', response.message, 'Message should match');
  }

  @IsTest
  static void testInvoke_CredentialsWithoutToken() {
    // Given
    Map<String, String> credentialsWithoutToken = new Map<String, String>{
      'key' => 'value',
      'other' => 'data'
    };
    TestHttpClient client = new TestHttpClient(
      credentialsWithoutToken,
      'https://api.example.com'
    );

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "success"}')
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'GET',
      'test/endpoint',
      null,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(
      null,
      response,
      'Response should not be null even without token'
    );
    System.assertEquals('success', response.message, 'Message should match');
  }

  @IsTest
  static void testInvoke_CredentialsWithEmptyToken() {
    // Given
    Map<String, String> credentialsWithEmptyToken = new Map<String, String>{
      'token' => ''
    };
    TestHttpClient client = new TestHttpClient(
      credentialsWithEmptyToken,
      'https://api.example.com'
    );

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "success"}')
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'GET',
      'test/endpoint',
      null,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(
      null,
      response,
      'Response should not be null even with empty token'
    );
    System.assertEquals('success', response.message, 'Message should match');
  }

  @IsTest
  static void testInvoke_CredentialsWithNullToken() {
    // Given
    Map<String, String> credentialsWithNullToken = new Map<String, String>{
      'token' => null
    };
    TestHttpClient client = new TestHttpClient(
      credentialsWithNullToken,
      'https://api.example.com'
    );

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "success"}')
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'GET',
      'test/endpoint',
      null,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(
      null,
      response,
      'Response should not be null even with null token'
    );
    System.assertEquals('success', response.message, 'Message should match');
  }

  @IsTest
  static void testInvoke_WithFineLogging() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    Map<String, String> additionalHeaders = new Map<String, String>{
      'X-Custom-Header' => 'custom-value'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com',
      additionalHeaders
    );

    // Set up a mock to return true for fine logging to trigger the logging code
    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "success", "code": 200}')
    );

    Map<String, Object> requestBody = new Map<String, Object>{
      'name' => 'test',
      'value' => 'data'
    };

    // When
    Test.startTest();
    // This test covers the logging code paths including the credential handling logging
    TestResponse response = (TestResponse) client.testInvoke(
      'POST',
      'test/{id}/endpoint',
      new Map<String, String>{ 'id' => '123' },
      new Map<String, String>{ 'filter' => 'active' },
      requestBody,
      30000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals('success', response.message, 'Message should match');
    System.assertEquals(200, response.code, 'Code should match');
  }

  // ============================================================
  // New Authentication Pattern Tests
  // ============================================================

  /**
   * @description Test client that uses new setAuthentication method
   */
  private class TestHttpClientWithSetAuth extends HttpClient {
    private String apiKey;

    public TestHttpClientWithSetAuth(String apiKey) {
      this.apiKey = apiKey;
    }

    protected override String getBaseUrl() {
      return 'https://api.example.com';
    }

    protected override void setAuthentication(HttpRequest request) {
      if (String.isNotBlank(apiKey)) {
        request.setHeader('x-api-key', apiKey);
      }
    }

    // Expose protected methods for testing
    public Object testInvoke(
      String method,
      String pathTemplate,
      Map<String, String> pathParameters,
      Map<String, String> queryParameters,
      Object requestBody,
      Integer timeOutInMs,
      Type responseType
    ) {
      return this.invoke(
        method,
        pathTemplate,
        pathParameters,
        queryParameters,
        requestBody,
        timeOutInMs,
        responseType
      );
    }
  }

  /**
   * @description Test client that uses customizeRequest method
   */
  private class TestHttpClientWithCustomization extends HttpClient {
    private String apiKey;
    private String apiVersion;

    public TestHttpClientWithCustomization(String apiKey, String apiVersion) {
      this.apiKey = apiKey;
      this.apiVersion = apiVersion;
    }

    protected override String getBaseUrl() {
      return 'https://api.example.com';
    }

    protected override void setAuthentication(HttpRequest request) {
      if (String.isNotBlank(apiKey)) {
        request.setHeader('x-api-key', apiKey);
      }
    }

    protected override HttpRequest customizeRequest(HttpRequest request) {
      if (String.isNotBlank(apiVersion)) {
        request.setHeader('api-version', apiVersion);
      }
      return request;
    }

    // Expose protected methods for testing
    public Object testInvoke(
      String method,
      String pathTemplate,
      Map<String, String> pathParameters,
      Map<String, String> queryParameters,
      Object requestBody,
      Integer timeOutInMs,
      Type responseType
    ) {
      return this.invoke(
        method,
        pathTemplate,
        pathParameters,
        queryParameters,
        requestBody,
        timeOutInMs,
        responseType
      );
    }
  }

  @IsTest
  static void testInvoke_WithSetAuthentication() {
    // Given
    TestHttpClientWithSetAuth client = new TestHttpClientWithSetAuth(
      'test-api-key-123'
    );

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "success", "code": 200}')
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'GET',
      'test/endpoint',
      null,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals('success', response.message, 'Message should match');
    System.assertEquals(200, response.code, 'Code should match');
  }

  @IsTest
  static void testInvoke_WithCustomizeRequest() {
    // Given
    TestHttpClientWithCustomization client = new TestHttpClientWithCustomization(
      'test-api-key',
      '2023-11-01'
    );

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "success", "code": 200}')
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'POST',
      'test/endpoint',
      null,
      null,
      new Map<String, String>{ 'test' => 'data' },
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals('success', response.message, 'Message should match');
  }

  @IsTest
  static void testInvoke_WithJsonlResponse() {
    // Given
    TestHttpClientWithSetAuth client = new TestHttpClientWithSetAuth(
      'test-api-key'
    );

    // Mock JSONL response
    String jsonlBody = '{"message": "first", "code": 1}\n{"message": "second", "code": 2}\n{"message": "third", "code": 3}';
    Map<String, String> headers = new Map<String, String>{
      'Content-Type' => 'application/x-jsonlines'
    };
    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, jsonlBody, headers)
    );

    // When
    Test.startTest();
    List<Object> responses = (List<Object>) client.testInvoke(
      'GET',
      'test/endpoint',
      null,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, responses, 'Response should not be null');
    System.assertEquals(3, responses.size(), 'Should have 3 responses');

    TestResponse first = (TestResponse) responses[0];
    System.assertEquals('first', first.message, 'First message should match');
    System.assertEquals(1, first.code, 'First code should match');

    TestResponse second = (TestResponse) responses[1];
    System.assertEquals(
      'second',
      second.message,
      'Second message should match'
    );
    System.assertEquals(2, second.code, 'Second code should match');

    TestResponse third = (TestResponse) responses[2];
    System.assertEquals('third', third.message, 'Third message should match');
    System.assertEquals(3, third.code, 'Third code should match');
  }

  @IsTest
  static void testInvoke_WithJsonlResponse_CaseInsensitiveHeader() {
    // Given
    TestHttpClientWithSetAuth client = new TestHttpClientWithSetAuth(
      'test-api-key'
    );

    // Mock JSONL response with different case header
    String jsonlBody = '{"message": "first", "code": 1}\n{"message": "second", "code": 2}';
    Map<String, String> headers = new Map<String, String>{
      'content-type' => 'application/x-jsonlines' // lowercase
    };
    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, jsonlBody, headers)
    );

    // When
    Test.startTest();
    List<Object> responses = (List<Object>) client.testInvoke(
      'GET',
      'test/endpoint',
      null,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, responses, 'Response should not be null');
    System.assertEquals(2, responses.size(), 'Should have 2 responses');
  }

  @IsTest
  static void testInvoke_WithJsonlResponse_EmptyLines() {
    // Given
    TestHttpClientWithSetAuth client = new TestHttpClientWithSetAuth(
      'test-api-key'
    );

    // Mock JSONL response with empty lines
    String jsonlBody = '{"message": "first", "code": 1}\n\n{"message": "second", "code": 2}\n\n';
    Map<String, String> headers = new Map<String, String>{
      'Content-Type' => 'application/x-jsonlines'
    };
    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, jsonlBody, headers)
    );

    // When
    Test.startTest();
    List<Object> responses = (List<Object>) client.testInvoke(
      'GET',
      'test/endpoint',
      null,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, responses, 'Response should not be null');
    System.assertEquals(
      2,
      responses.size(),
      'Should have 2 responses (empty lines ignored)'
    );
  }

  @IsTest
  static void testInvoke_WithJsonlResponse_ReservedKeywords() {
    // Given
    TestHttpClientWithSetAuth client = new TestHttpClientWithSetAuth(
      'test-api-key'
    );

    // Mock JSONL response with reserved keywords
    String jsonlBody = '{"message": "first", "end": "value1"}\n{"message": "second", "class": "value2"}';
    Map<String, String> headers = new Map<String, String>{
      'Content-Type' => 'application/x-jsonlines'
    };
    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, jsonlBody, headers)
    );

    // When
    Test.startTest();
    List<Object> responses = (List<Object>) client.testInvoke(
      'GET',
      'test/endpoint',
      null,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, responses, 'Response should not be null');
    System.assertEquals(2, responses.size(), 'Should have 2 responses');

    TestResponse first = (TestResponse) responses[0];
    System.assertEquals(
      'value1',
      first.end_x,
      'Reserved keyword should be handled'
    );
  }

  // ============================================================
  // Integration Tests
  // ============================================================

  @IsTest
  static void testInvoke_WithOutboundReservedKeywordTransformation() {
    // Given
    TestHttpClientWithSetAuth client = new TestHttpClientWithSetAuth(
      'test-api-key'
    );

    // Create a mock that captures the request body
    MockHttpResponseWithRequestCapture mockHttp = new MockHttpResponseWithRequestCapture(
      200,
      '{"message": "success", "code": 200}'
    );
    Test.setMock(HttpCalloutMock.class, mockHttp);

    // Request body with reserved keywords that have _x suffix
    Map<String, String> requestBody = new Map<String, String>{
      'end_x' => 'end value',
      'class_x' => 'class value',
      'global_x' => 'global value',
      'normalField' => 'normal value'
    };

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'POST',
      'test/endpoint',
      null,
      null,
      requestBody,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then - verify the request body was transformed
    String capturedBody = mockHttp.getCapturedRequestBody();
    System.assertNotEquals(
      null,
      capturedBody,
      'Request body should be captured'
    );

    // Parse the captured body to verify transformations
    Map<String, Object> sentBody = (Map<String, Object>) JSON.deserializeUntyped(
      capturedBody
    );
    System.assertEquals(
      'end value',
      sentBody.get('end'),
      'end_x should be transformed to end'
    );
    System.assertEquals(
      'class value',
      sentBody.get('class'),
      'class_x should be transformed to class'
    );
    System.assertEquals(
      'global value',
      sentBody.get('global'),
      'global_x should be transformed to global'
    );
    System.assertEquals(
      'normal value',
      sentBody.get('normalField'),
      'normalField should remain unchanged'
    );

    // Verify the _x fields are not present
    System.assertEquals(
      false,
      sentBody.containsKey('end_x'),
      'end_x should not be present'
    );
    System.assertEquals(
      false,
      sentBody.containsKey('class_x'),
      'class_x should not be present'
    );
    System.assertEquals(
      false,
      sentBody.containsKey('global_x'),
      'global_x should not be present'
    );
  }

  @IsTest
  static void testInvoke_WithOutboundReservedKeywordTransformation_ComplexNesting() {
    // Given
    TestHttpClientWithSetAuth client = new TestHttpClientWithSetAuth(
      'test-api-key'
    );

    // Create a mock that captures the request body
    MockHttpResponseWithRequestCapture mockHttp = new MockHttpResponseWithRequestCapture(
      200,
      '{"message": "success", "code": 200}'
    );
    Test.setMock(HttpCalloutMock.class, mockHttp);

    // Complex nested request body with reserved keywords
    Map<String, Object> requestBody = new Map<String, Object>{
      'system_x' => 'system value',
      'nested' => new Map<String, Object>{
        'object_x' => 'object value',
        'items' => new List<Map<String, Object>>{
          new Map<String, Object>{
            'trigger_x' => 'trigger value',
            'normalField' => 'normal'
          }
        }
      }
    };

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'POST',
      'test/endpoint',
      null,
      null,
      requestBody,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then - verify nested structures were transformed correctly
    String capturedBody = mockHttp.getCapturedRequestBody();
    Map<String, Object> sentBody = (Map<String, Object>) JSON.deserializeUntyped(
      capturedBody
    );

    System.assertEquals(
      'system value',
      sentBody.get('system'),
      'system_x should be transformed'
    );

    Map<String, Object> nested = (Map<String, Object>) sentBody.get('nested');
    System.assertEquals(
      'object value',
      nested.get('object'),
      'Nested object_x should be transformed'
    );

    List<Object> arrayItems = (List<Object>) nested.get('items');
    Map<String, Object> firstItem = (Map<String, Object>) arrayItems[0];
    System.assertEquals(
      'trigger value',
      firstItem.get('trigger'),
      'Array item trigger_x should be transformed'
    );
    System.assertEquals(
      'normal',
      firstItem.get('normalField'),
      'Normal fields should remain unchanged'
    );
  }

  @IsTest
  static void testFullIntegration_Success() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    String responseJson = '{"message": "success", "end": "reserved", "image": {"data": "filtered"}, "code": 200}';
    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, responseJson)
    );

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'GET',
      'test/endpoint',
      null,
      null,
      null,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals('success', response.message, 'Message should match');
    System.assertEquals(
      'reserved',
      response.end_x,
      'Reserved keyword should be replaced'
    );
    System.assertEquals(200, response.code, 'Code should match');
  }

  @IsTest
  static void testFullIntegration_ErrorHandling() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(400, '{"error": {"message": "Bad request"}}')
    );

    // When/Then
    Test.startTest();
    try {
      client.testInvoke(
        'GET',
        'test/endpoint',
        null,
        null,
        null,
        60000,
        TestResponse.class
      );
      System.assert(false, 'Should throw HttpClientException');
    } catch (HttpClientException e) {
      System.assert(
        e.getMessage().contains('400'),
        'Exception should contain status code'
      );
      System.assert(
        e.getMessage().contains('Bad request'),
        'Exception should contain error message'
      );
    }
    Test.stopTest();
  }

  // ============================================================
  // multipartInvoke() Method Tests
  // ============================================================

  /**
   * @description Test client that exposes multipartInvoke for testing
   */
  private class TestHttpClientWithMultipart extends HttpClient {
    private Map<String, String> mockCredentials;
    private String mockBaseUrl;

    public TestHttpClientWithMultipart(
      Map<String, String> credentials,
      String baseUrl
    ) {
      this.mockCredentials = credentials;
      this.mockBaseUrl = baseUrl;
    }

    protected override String getBaseUrl() {
      return this.mockBaseUrl;
    }

    protected override void setAuthentication(HttpRequest request) {
      if (mockCredentials != null && mockCredentials.containsKey('token')) {
        request.setHeader(
          'Authorization',
          'Bearer ' + mockCredentials.get('token')
        );
      }
    }

    // Expose protected method for testing
    public Object testMultipartInvoke(
      String method,
      String pathTemplate,
      Map<String, String> pathParameters,
      Map<String, String> queryParameters,
      Map<String, Object> formFields,
      Integer timeOutInMs,
      Type responseType
    ) {
      return this.multipartInvoke(
        method,
        pathTemplate,
        pathParameters,
        queryParameters,
        formFields,
        timeOutInMs,
        responseType
      );
    }
  }

  /**
   * @description Test response type for multipart responses
   */
  public class MultipartUploadResponse {
    public String uploadId;
    public String status;
    public Integer size;
  }

  @IsTest
  static void testMultipartInvoke_TextFieldsOnly() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    Map<String, Object> formFields = new Map<String, Object>{
      'bucketName' => 'test-bucket',
      'objectPath' => 'files/document.pdf',
      'metadata' => 'test-metadata'
    };

    MockHttpResponseWithRequestCapture mockResponse = new MockHttpResponseWithRequestCapture(
      200,
      '{"uploadId": "upload-123", "status": "success", "size": 1024}'
    );
    Test.setMock(HttpCalloutMock.class, mockResponse);

    // When
    Test.startTest();
    MultipartUploadResponse response = (MultipartUploadResponse) client.testMultipartInvoke(
      'POST',
      'storage/upload',
      null,
      null,
      formFields,
      30000,
      MultipartUploadResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals(
      'upload-123',
      response.uploadId,
      'Upload ID should match'
    );
    System.assertEquals('success', response.status, 'Status should match');
    System.assertEquals(1024, response.size, 'Size should match');

    // Verify request format
    String capturedBody = mockResponse.getCapturedRequestBody();
    System.assert(
      capturedBody.contains(
        'Content-Disposition: form-data; name="bucketName"'
      ),
      'Should contain bucketName field'
    );
    System.assert(
      capturedBody.contains('test-bucket'),
      'Should contain bucket value'
    );
    System.assert(
      capturedBody.contains(
        'Content-Disposition: form-data; name="objectPath"'
      ),
      'Should contain objectPath field'
    );
    System.assert(
      capturedBody.contains('files/document.pdf'),
      'Should contain path value'
    );
    System.assert(
      !capturedBody.contains('Content-Transfer-Encoding: base64'),
      'Text fields should not have base64 encoding'
    );
  }

  @IsTest
  static void testMultipartInvoke_MixedTextAndBlobFields() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    Blob testBlob = Blob.valueOf('Test file content');
    Map<String, Object> formFields = new Map<String, Object>{
      'bucketName' => 'test-bucket',
      'objectPath' => 'files/document.pdf',
      'file' => testBlob,
      'contentType' => 'application/pdf'
    };

    MockHttpResponseWithRequestCapture mockResponse = new MockHttpResponseWithRequestCapture(
      200,
      '{"uploadId": "upload-456", "status": "success", "size": 2048}'
    );
    Test.setMock(HttpCalloutMock.class, mockResponse);

    // When
    Test.startTest();
    MultipartUploadResponse response = (MultipartUploadResponse) client.testMultipartInvoke(
      'POST',
      'storage/upload',
      null,
      null,
      formFields,
      30000,
      MultipartUploadResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals(
      'upload-456',
      response.uploadId,
      'Upload ID should match'
    );

    // Verify request format
    String capturedBody = mockResponse.getCapturedRequestBody();

    // Verify text fields are NOT base64 encoded
    System.assert(
      capturedBody.contains(
        'Content-Disposition: form-data; name="bucketName"'
      ),
      'Should contain bucketName field'
    );
    System.assert(
      capturedBody.contains('test-bucket'),
      'Should contain plain text bucket value'
    );

    // Verify Blob field IS base64 encoded
    System.assert(
      capturedBody.contains(
        'Content-Disposition: form-data; name="file"; filename="file"'
      ),
      'Should contain file field with filename'
    );
    System.assert(
      capturedBody.contains('Content-Type: application/octet-stream'),
      'Blob field should have octet-stream content type'
    );
    System.assert(
      capturedBody.contains('Content-Transfer-Encoding: base64'),
      'Blob field should have base64 transfer encoding'
    );

    // Verify the blob is base64 encoded
    String expectedBase64 = EncodingUtil.base64Encode(testBlob);
    System.assert(
      capturedBody.contains(expectedBase64),
      'Should contain base64 encoded blob data'
    );
  }

  @IsTest
  static void testMultipartInvoke_MultipleBlobFields() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    Blob blob1 = Blob.valueOf('First file content');
    Blob blob2 = Blob.valueOf('Second file content');
    Map<String, Object> formFields = new Map<String, Object>{
      'file1' => blob1,
      'file2' => blob2,
      'description' => 'Multiple files'
    };

    MockHttpResponseWithRequestCapture mockResponse = new MockHttpResponseWithRequestCapture(
      200,
      '{"uploadId": "upload-789", "status": "success", "size": 3072}'
    );
    Test.setMock(HttpCalloutMock.class, mockResponse);

    // When
    Test.startTest();
    MultipartUploadResponse response = (MultipartUploadResponse) client.testMultipartInvoke(
      'POST',
      'storage/upload-multiple',
      null,
      null,
      formFields,
      30000,
      MultipartUploadResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');

    // Verify request format
    String capturedBody = mockResponse.getCapturedRequestBody();

    // Verify both blobs are base64 encoded
    System.assert(
      capturedBody.contains(
        'Content-Disposition: form-data; name="file1"; filename="file1"'
      ),
      'Should contain file1 field'
    );
    System.assert(
      capturedBody.contains(
        'Content-Disposition: form-data; name="file2"; filename="file2"'
      ),
      'Should contain file2 field'
    );

    String expectedBase64_1 = EncodingUtil.base64Encode(blob1);
    String expectedBase64_2 = EncodingUtil.base64Encode(blob2);
    System.assert(
      capturedBody.contains(expectedBase64_1),
      'Should contain first blob base64 encoded'
    );
    System.assert(
      capturedBody.contains(expectedBase64_2),
      'Should contain second blob base64 encoded'
    );

    // Count occurrences of base64 encoding header
    Integer base64Count = capturedBody.countMatches(
      'Content-Transfer-Encoding: base64'
    );
    System.assertEquals(
      2,
      base64Count,
      'Should have base64 encoding for both blobs'
    );
  }

  @IsTest
  static void testMultipartInvoke_WithPathParameters() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    Map<String, String> pathParams = new Map<String, String>{
      'bucket' => 'my-bucket',
      'folder' => 'documents/2024'
    };

    Map<String, Object> formFields = new Map<String, Object>{
      'file' => Blob.valueOf('test content')
    };

    MockHttpResponseWithRequestCapture mockResponse = new MockHttpResponseWithRequestCapture(
      200,
      '{"uploadId": "upload-abc", "status": "success", "size": 512}'
    );
    Test.setMock(HttpCalloutMock.class, mockResponse);

    // When
    Test.startTest();
    MultipartUploadResponse response = (MultipartUploadResponse) client.testMultipartInvoke(
      'POST',
      'storage/{bucket}/upload/{+folder}',
      pathParams,
      null,
      formFields,
      30000,
      MultipartUploadResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals(
      'upload-abc',
      response.uploadId,
      'Upload ID should match'
    );
  }

  @IsTest
  static void testMultipartInvoke_WithQueryParameters() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    Map<String, String> queryParams = new Map<String, String>{
      'uploadType' => 'multipart',
      'fields' => 'id,name,size'
    };

    Map<String, Object> formFields = new Map<String, Object>{
      'file' => Blob.valueOf('test content'),
      'name' => 'document.pdf'
    };

    MockHttpResponseWithRequestCapture mockResponse = new MockHttpResponseWithRequestCapture(
      200,
      '{"uploadId": "upload-def", "status": "success", "size": 768}'
    );
    Test.setMock(HttpCalloutMock.class, mockResponse);

    // When
    Test.startTest();
    MultipartUploadResponse response = (MultipartUploadResponse) client.testMultipartInvoke(
      'POST',
      'storage/upload',
      null,
      queryParams,
      formFields,
      30000,
      MultipartUploadResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals(
      'upload-def',
      response.uploadId,
      'Upload ID should match'
    );
  }

  @IsTest
  static void testMultipartInvoke_EmptyFormFields() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    Map<String, Object> formFields = new Map<String, Object>();

    MockHttpResponseWithRequestCapture mockResponse = new MockHttpResponseWithRequestCapture(
      200,
      '{"uploadId": "upload-empty", "status": "success", "size": 0}'
    );
    Test.setMock(HttpCalloutMock.class, mockResponse);

    // When
    Test.startTest();
    MultipartUploadResponse response = (MultipartUploadResponse) client.testMultipartInvoke(
      'POST',
      'storage/upload',
      null,
      null,
      formFields,
      30000,
      MultipartUploadResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');

    // Verify request has valid multipart structure with no fields
    String capturedBody = mockResponse.getCapturedRequestBody();
    System.assert(
      capturedBody.contains('----WebKitFormBoundary'),
      'Should contain boundary marker'
    );
  }

  @IsTest
  static void testMultipartInvoke_NullFormFields() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    MockHttpResponseWithRequestCapture mockResponse = new MockHttpResponseWithRequestCapture(
      200,
      '{"uploadId": "upload-null", "status": "success", "size": 0}'
    );
    Test.setMock(HttpCalloutMock.class, mockResponse);

    // When
    Test.startTest();
    MultipartUploadResponse response = (MultipartUploadResponse) client.testMultipartInvoke(
      'POST',
      'storage/upload',
      null,
      null,
      null,
      30000,
      MultipartUploadResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');

    // Verify request has valid multipart structure with no fields
    String capturedBody = mockResponse.getCapturedRequestBody();
    System.assert(
      capturedBody.contains('----WebKitFormBoundary'),
      'Should contain boundary marker'
    );
  }

  @IsTest
  static void testMultipartInvoke_NullFieldValue_Skipped() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    Map<String, Object> formFields = new Map<String, Object>{
      'bucketName' => 'test-bucket',
      'nullField' => null,
      'objectPath' => 'files/document.pdf'
    };

    MockHttpResponseWithRequestCapture mockResponse = new MockHttpResponseWithRequestCapture(
      200,
      '{"uploadId": "upload-skip", "status": "success", "size": 256}'
    );
    Test.setMock(HttpCalloutMock.class, mockResponse);

    // When
    Test.startTest();
    MultipartUploadResponse response = (MultipartUploadResponse) client.testMultipartInvoke(
      'POST',
      'storage/upload',
      null,
      null,
      formFields,
      30000,
      MultipartUploadResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');

    // Verify null field is NOT in request body
    String capturedBody = mockResponse.getCapturedRequestBody();
    System.assert(
      !capturedBody.contains('nullField'),
      'Null field should be skipped'
    );
    System.assert(
      capturedBody.contains('bucketName'),
      'Non-null fields should be included'
    );
    System.assert(
      capturedBody.contains('objectPath'),
      'Non-null fields should be included'
    );
  }

  @IsTest
  static void testMultipartInvoke_ResponseDeserialization() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    Map<String, Object> formFields = new Map<String, Object>{
      'file' => Blob.valueOf('test')
    };

    // Response with various data types
    String jsonResponse = '{"uploadId": "id-123", "status": "completed", "size": 4096}';
    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, jsonResponse)
    );

    // When
    Test.startTest();
    MultipartUploadResponse response = (MultipartUploadResponse) client.testMultipartInvoke(
      'POST',
      'storage/upload',
      null,
      null,
      formFields,
      30000,
      MultipartUploadResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals(
      'id-123',
      response.uploadId,
      'Upload ID should be deserialized correctly'
    );
    System.assertEquals(
      'completed',
      response.status,
      'Status should be deserialized correctly'
    );
    System.assertEquals(
      4096,
      response.size,
      'Size should be deserialized correctly'
    );
  }

  @IsTest
  static void testMultipartInvoke_HttpError400() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    Map<String, Object> formFields = new Map<String, Object>{
      'file' => Blob.valueOf('test')
    };

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(400, '{"error": {"message": "Invalid file format"}}')
    );

    // When/Then
    Test.startTest();
    try {
      client.testMultipartInvoke(
        'POST',
        'storage/upload',
        null,
        null,
        formFields,
        30000,
        MultipartUploadResponse.class
      );
      System.assert(false, 'Should throw HttpClientException');
    } catch (HttpClientException e) {
      System.assert(
        e.getMessage().contains('400'),
        'Exception should contain status code'
      );
      System.assert(
        e.getMessage().contains('Invalid file format'),
        'Exception should contain error message'
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testMultipartInvoke_HttpError500() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    Map<String, Object> formFields = new Map<String, Object>{
      'file' => Blob.valueOf('test')
    };

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(
        500,
        '{"error": {"message": "Internal server error"}}'
      )
    );

    // When/Then
    Test.startTest();
    try {
      client.testMultipartInvoke(
        'POST',
        'storage/upload',
        null,
        null,
        formFields,
        30000,
        MultipartUploadResponse.class
      );
      System.assert(false, 'Should throw HttpClientException');
    } catch (HttpClientException e) {
      System.assert(
        e.getMessage().contains('Server error'),
        'Exception should mention server error'
      );
      System.assert(
        e.getMessage().contains('Internal server error'),
        'Exception should contain specific error'
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testMultipartInvoke_EmptyResponse() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    Map<String, Object> formFields = new Map<String, Object>{
      'file' => Blob.valueOf('test')
    };

    Test.setMock(HttpCalloutMock.class, new MockHttpResponse(200, ''));

    // When
    Test.startTest();
    MultipartUploadResponse response = (MultipartUploadResponse) client.testMultipartInvoke(
      'POST',
      'storage/upload',
      null,
      null,
      formFields,
      30000,
      MultipartUploadResponse.class
    );
    Test.stopTest();

    // Then
    System.assertEquals(
      null,
      response,
      'Empty response body should return null'
    );
  }

  @IsTest
  static void testMultipartInvoke_BoundaryFormat() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    Map<String, Object> formFields = new Map<String, Object>{
      'testField' => 'testValue'
    };

    MockHttpResponseWithRequestCapture mockResponse = new MockHttpResponseWithRequestCapture(
      200,
      '{"uploadId": "test", "status": "success", "size": 100}'
    );
    Test.setMock(HttpCalloutMock.class, mockResponse);

    // When
    Test.startTest();
    client.testMultipartInvoke(
      'POST',
      'storage/upload',
      null,
      null,
      formFields,
      30000,
      MultipartUploadResponse.class
    );
    Test.stopTest();

    // Then - Verify boundary format
    String capturedBody = mockResponse.getCapturedRequestBody();

    // Boundary marker should contain ----WebKitFormBoundary
    System.assert(
      capturedBody.contains('----WebKitFormBoundary'),
      'Body should contain ----WebKitFormBoundary boundary marker'
    );

    // Should have closing boundary with --
    System.assert(
      capturedBody.endsWith('--\r\n'),
      'Should end with closing boundary marker --\\r\\n'
    );

    // Count boundary occurrences (each field part + closing)
    Integer boundaryCount = 0;
    Integer index = 0;
    while (
      (index = capturedBody.indexOf('----WebKitFormBoundary', index)) != -1
    ) {
      boundaryCount++;
      index += 22; // Length of '----WebKitFormBoundary'
    }
    // Should have at least 2: one for the field part and one for closing boundary
    System.assert(
      boundaryCount >= 2,
      'Should have at least 2 boundary markers (field + closing)'
    );

    // Verify the field is present
    System.assert(
      capturedBody.contains('testField'),
      'Should contain the test field name'
    );
    System.assert(
      capturedBody.contains('testValue'),
      'Should contain the test field value'
    );
  }

  @IsTest
  static void testMultipartInvoke_ContentTypeHeader() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    Map<String, Object> formFields = new Map<String, Object>{
      'file' => Blob.valueOf('test')
    };

    MockHttpResponseWithRequestCapture mockResponse = new MockHttpResponseWithRequestCapture(
      200,
      '{"uploadId": "test", "status": "success", "size": 100}'
    );
    Test.setMock(HttpCalloutMock.class, mockResponse);

    // When
    Test.startTest();
    client.testMultipartInvoke(
      'POST',
      'storage/upload',
      null,
      null,
      formFields,
      30000,
      MultipartUploadResponse.class
    );
    Test.stopTest();

    // Then - Note: We can't directly verify headers in the mock, but we can verify
    // the body structure which is the critical part for multipart
    String capturedBody = mockResponse.getCapturedRequestBody();
    System.assert(
      capturedBody.contains('----WebKitFormBoundary'),
      'Body should contain boundary marker'
    );
  }

  // ============================================================
  // invokeForBlob() Method Tests
  // ============================================================

  /**
   * @description Mock HTTP callout class that returns binary content
   */
  private class MockBlobHttpResponse implements HttpCalloutMock {
    private Integer statusCode;
    private Blob responseBlob;
    private Map<String, String> headers;

    public MockBlobHttpResponse(Integer statusCode, Blob responseBlob) {
      this.statusCode = statusCode;
      this.responseBlob = responseBlob;
      this.headers = new Map<String, String>();
    }

    public MockBlobHttpResponse(
      Integer statusCode,
      Blob responseBlob,
      Map<String, String> headers
    ) {
      this.statusCode = statusCode;
      this.responseBlob = responseBlob;
      this.headers = headers;
    }

    public HTTPResponse respond(HTTPRequest request) {
      HttpResponse response = new HttpResponse();
      response.setStatusCode(statusCode);
      response.setBodyAsBlob(responseBlob);

      // Set headers if provided
      for (String headerKey : headers.keySet()) {
        response.setHeader(headerKey, headers.get(headerKey));
      }

      return response;
    }
  }

  @IsTest
  static void testInvokeForBlob_Success_GET() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Blob expectedBlob = Blob.valueOf('This is binary file content');
    Test.setMock(
      HttpCalloutMock.class,
      new MockBlobHttpResponse(200, expectedBlob)
    );

    // When
    Test.startTest();
    Blob result = client.testInvokeForBlob(
      'GET',
      'storage/download',
      null,
      null,
      null,
      60000
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, result, 'Result should not be null');
    System.assertEquals(
      expectedBlob.toString(),
      result.toString(),
      'Blob content should match'
    );
  }

  @IsTest
  static void testInvokeForBlob_WithQueryParameters() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Map<String, String> queryParams = new Map<String, String>{
      'bucketName' => 'test-bucket',
      'objectPath' => 'path/to/file.pdf',
      'generation' => '123456'
    };

    Blob expectedBlob = Blob.valueOf('PDF file content');
    Test.setMock(
      HttpCalloutMock.class,
      new MockBlobHttpResponse(200, expectedBlob)
    );

    // When
    Test.startTest();
    Blob result = client.testInvokeForBlob(
      'GET',
      'storage/downloadFile',
      null,
      queryParams,
      null,
      60000
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, result, 'Result should not be null');
    System.assertEquals(
      expectedBlob.toString(),
      result.toString(),
      'Blob content should match'
    );
  }

  @IsTest
  static void testInvokeForBlob_WithPathParameters() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Map<String, String> pathParams = new Map<String, String>{
      'bucketId' => 'bucket-123',
      'filePath' => 'documents/report.pdf'
    };

    Blob expectedBlob = Blob.valueOf('Report content');
    Test.setMock(
      HttpCalloutMock.class,
      new MockBlobHttpResponse(200, expectedBlob)
    );

    // When
    Test.startTest();
    Blob result = client.testInvokeForBlob(
      'GET',
      'buckets/{bucketId}/files/{+filePath}',
      pathParams,
      null,
      null,
      60000
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, result, 'Result should not be null');
    System.assertEquals(
      expectedBlob.toString(),
      result.toString(),
      'Blob content should match'
    );
  }

  @IsTest
  static void testInvokeForBlob_404Error() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Blob emptyBlob = Blob.valueOf('{"error":"File not found"}');
    Test.setMock(
      HttpCalloutMock.class,
      new MockBlobHttpResponse(404, emptyBlob)
    );

    // When/Then
    Test.startTest();
    try {
      client.testInvokeForBlob(
        'GET',
        'storage/downloadFile',
        null,
        null,
        null,
        60000
      );
      System.assert(false, 'Should throw HttpClientException for 404');
    } catch (HttpClientException e) {
      System.assert(
        e.getMessage().contains('404') ||
        e.getMessage().contains('Resource not found'),
        'Exception should contain 404 or resource not found message'
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testInvokeForBlob_500Error() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Blob errorBlob = Blob.valueOf('{"error":"Internal server error"}');
    Test.setMock(
      HttpCalloutMock.class,
      new MockBlobHttpResponse(500, errorBlob)
    );

    // When/Then
    Test.startTest();
    try {
      client.testInvokeForBlob(
        'GET',
        'storage/downloadFile',
        null,
        null,
        null,
        60000
      );
      System.assert(false, 'Should throw HttpClientException for 500');
    } catch (HttpClientException e) {
      System.assert(
        e.getMessage().contains('500') ||
        e.getMessage().contains('Server error'),
        'Exception should contain 500 or server error message'
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testInvokeForBlob_201StatusCode() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Blob expectedBlob = Blob.valueOf('Created content');
    Test.setMock(
      HttpCalloutMock.class,
      new MockBlobHttpResponse(201, expectedBlob)
    );

    // When
    Test.startTest();
    Blob result = client.testInvokeForBlob(
      'POST',
      'storage/create',
      null,
      null,
      new Map<String, String>{ 'name' => 'test' },
      60000
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, result, 'Result should not be null');
    System.assertEquals(
      expectedBlob.toString(),
      result.toString(),
      'Should accept 201 status code'
    );
  }

  @IsTest
  static void testInvokeForBlob_DefaultTimeout() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Blob expectedBlob = Blob.valueOf('Content');
    Test.setMock(
      HttpCalloutMock.class,
      new MockBlobHttpResponse(200, expectedBlob)
    );

    // When
    Test.startTest();
    Blob result = client.testInvokeForBlob(
      'GET',
      'storage/download',
      null,
      null,
      null,
      null // Pass null timeout to test default
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(
      null,
      result,
      'Result should not be null with default timeout'
    );
    System.assertEquals(
      expectedBlob.toString(),
      result.toString(),
      'Blob content should match'
    );
  }

  @IsTest
  static void testInvokeForBlob_LargeBinaryContent() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    // Create a large blob (simulate a file download)
    String largeContent = '';
    for (Integer i = 0; i < 100; i++) {
      largeContent += 'This is line ' + i + ' of the file content.\n';
    }
    Blob expectedBlob = Blob.valueOf(largeContent);
    Test.setMock(
      HttpCalloutMock.class,
      new MockBlobHttpResponse(200, expectedBlob)
    );

    // When
    Test.startTest();
    Blob result = client.testInvokeForBlob(
      'GET',
      'storage/downloadFile',
      null,
      null,
      null,
      60000
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, result, 'Result should not be null');
    System.assertEquals(
      expectedBlob.size(),
      result.size(),
      'Blob size should match for large content'
    );
  }

  @IsTest
  static void testInvokeForBlob_EmptyBlob() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Blob emptyBlob = Blob.valueOf('');
    Test.setMock(
      HttpCalloutMock.class,
      new MockBlobHttpResponse(200, emptyBlob)
    );

    // When
    Test.startTest();
    Blob result = client.testInvokeForBlob(
      'GET',
      'storage/download',
      null,
      null,
      null,
      60000
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(
      null,
      result,
      'Result should not be null even for empty blob'
    );
    System.assertEquals(0, result.size(), 'Empty blob should have size 0');
  }

  // ============================================================
  // Callout Tracking Tests
  // ============================================================

  @IsTest
  static void testCalloutTracking_WarningAt80Callouts() {
    // Given - Create a client and mock that returns success for all calls
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "ok"}')
    );

    // When - Make 81 callouts (threshold is 80)
    Test.startTest();
    for (Integer i = 0; i < 81; i++) {
      client.testInvoke(
        'GET',
        'test/endpoint',
        null,
        null,
        null,
        30000,
        TestResponse.class
      );
    }
    Test.stopTest();

    // Then - Verify warning was logged (we can't directly assert on Logger,
    // but this test ensures the code path executes without error)
    // The warning should have been logged at callout 80 and 81
    System.assert(true, 'Callout tracking should complete without error');
  }

  // ============================================================
  // Path Parameter Security Validation Tests
  // ============================================================

  @IsTest
  static void testInvoke_PathParameterWithDotDot_ThrowsException() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Map<String, String> pathParams = new Map<String, String>{
      'id' => '../../../etc/passwd'
    };

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "success"}')
    );

    // When/Then
    Test.startTest();
    try {
      client.testInvoke(
        'GET',
        'resources/{id}',
        pathParams,
        null,
        null,
        60000,
        TestResponse.class
      );
      System.assert(
        false,
        'Should throw IllegalArgumentException for path traversal'
      );
    } catch (IllegalArgumentException e) {
      System.assert(
        e.getMessage().contains('invalid characters'),
        'Exception should mention invalid characters: ' + e.getMessage()
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testInvoke_PathParameterWithDoubleSlash_ThrowsException() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Map<String, String> pathParams = new Map<String, String>{
      'path' => 'foo//bar'
    };

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "success"}')
    );

    // When/Then
    Test.startTest();
    try {
      client.testInvoke(
        'GET',
        'resources/{path}',
        pathParams,
        null,
        null,
        60000,
        TestResponse.class
      );
      System.assert(
        false,
        'Should throw IllegalArgumentException for double slash'
      );
    } catch (IllegalArgumentException e) {
      System.assert(
        e.getMessage().contains('invalid characters'),
        'Exception should mention invalid characters: ' + e.getMessage()
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testInvoke_PathParameterStartingWithSlash_ThrowsException() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Map<String, String> pathParams = new Map<String, String>{
      'path' => '/absolute/path'
    };

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "success"}')
    );

    // When/Then
    Test.startTest();
    try {
      client.testInvoke(
        'GET',
        'resources/{path}',
        pathParams,
        null,
        null,
        60000,
        TestResponse.class
      );
      System.assert(
        false,
        'Should throw IllegalArgumentException for absolute path'
      );
    } catch (IllegalArgumentException e) {
      System.assert(
        e.getMessage().contains('invalid characters'),
        'Exception should mention invalid characters: ' + e.getMessage()
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testInvoke_PathParameterNull_ThrowsException() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Map<String, String> pathParams = new Map<String, String>{ 'id' => null };

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"message": "success"}')
    );

    // When/Then
    Test.startTest();
    try {
      client.testInvoke(
        'GET',
        'resources/{id}',
        pathParams,
        null,
        null,
        60000,
        TestResponse.class
      );
      System.assert(
        false,
        'Should throw IllegalArgumentException for null path parameter'
      );
    } catch (IllegalArgumentException e) {
      System.assert(
        e.getMessage().contains('cannot be null'),
        'Exception should mention null: ' + e.getMessage()
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testMultipartInvoke_PathParameterWithDotDot_ThrowsException() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    Map<String, String> pathParams = new Map<String, String>{
      'bucket' => '../../../etc/passwd'
    };

    Map<String, Object> formFields = new Map<String, Object>{
      'file' => Blob.valueOf('test')
    };

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"status": "success"}')
    );

    // When/Then
    Test.startTest();
    try {
      client.testMultipartInvoke(
        'POST',
        'storage/{bucket}/upload',
        pathParams,
        null,
        formFields,
        30000,
        MultipartUploadResponse.class
      );
      System.assert(
        false,
        'Should throw IllegalArgumentException for path traversal in multipart'
      );
    } catch (IllegalArgumentException e) {
      System.assert(
        e.getMessage().contains('invalid characters'),
        'Exception should mention invalid characters: ' + e.getMessage()
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void testInvokeForBlob_PathParameterWithDotDot_ThrowsException() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Map<String, String> pathParams = new Map<String, String>{
      'fileId' => '../../../etc/passwd'
    };

    Blob expectedBlob = Blob.valueOf('test content');
    Test.setMock(
      HttpCalloutMock.class,
      new MockBlobHttpResponse(200, expectedBlob)
    );

    // When/Then
    Test.startTest();
    try {
      client.testInvokeForBlob(
        'GET',
        'files/{fileId}/content',
        pathParams,
        null,
        null,
        60000
      );
      System.assert(
        false,
        'Should throw IllegalArgumentException for path traversal in invokeForBlob'
      );
    } catch (IllegalArgumentException e) {
      System.assert(
        e.getMessage().contains('invalid characters'),
        'Exception should mention invalid characters: ' + e.getMessage()
      );
    }
    Test.stopTest();
  }

  // ============================================================
  // Multipart Blob Size Validation Tests
  // ============================================================

  @IsTest
  static void testMultipartInvoke_OversizedBlob_ThrowsException() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClientWithMultipart client = new TestHttpClientWithMultipart(
      credentials,
      'https://api.example.com'
    );

    // Create a blob larger than 4MB limit
    // We'll create a string that when converted to Blob exceeds limit
    // Each character is roughly 1 byte, so 4,000,001 characters = ~4MB + 1 byte
    String largeContent = 'X'.repeat(4000001);
    Blob oversizedBlob = Blob.valueOf(largeContent);

    Map<String, Object> formFields = new Map<String, Object>{
      'file' => oversizedBlob
    };

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponse(200, '{"status": "success"}')
    );

    // When/Then
    Test.startTest();
    try {
      client.testMultipartInvoke(
        'POST',
        'storage/upload',
        null,
        null,
        formFields,
        30000,
        MultipartUploadResponse.class
      );
      System.assert(false, 'Should throw CalloutException for oversized blob');
    } catch (CalloutException e) {
      System.assert(
        e.getMessage().contains('exceeds maximum'),
        'Exception should mention size limit: ' + e.getMessage()
      );
    }
    Test.stopTest();
  }

  // ============================================================
  // Image Field Filtering - Non-Image Fields Preserved
  // ============================================================

  @IsTest
  static void testBuildFilteredJson_ImageUrlNotFiltered() {
    // Given - Test that imageUrl, imageId, imagePath fields are NOT filtered
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    // JSON with various image-prefixed fields that should NOT be filtered
    String jsonInput = '{"message": "test", "imageUrl": "http://example.com/image.jpg", "imageId": "img-123", "imagePath": "/path/to/image", "imageCount": 5}';
    JSONParser parser = JSON.createParser(jsonInput);
    parser.nextToken();

    JSONGenerator gen = JSON.createGenerator(false);

    // When
    Test.startTest();
    client.testBuildFilteredJson(parser, gen);
    Test.stopTest();

    // Then - These fields should be preserved (not filtered)
    String result = gen.getAsString();
    System.assert(
      result.contains('"imageUrl"'),
      'imageUrl should NOT be filtered: ' + result
    );
    System.assert(
      result.contains('"imageId"'),
      'imageId should NOT be filtered: ' + result
    );
    System.assert(
      result.contains('"imagePath"'),
      'imagePath should NOT be filtered: ' + result
    );
    System.assert(
      result.contains('"imageCount"'),
      'imageCount should NOT be filtered: ' + result
    );
  }

  @IsTest
  static void testBuildFilteredJson_ImageDataFieldFiltered() {
    // Given - Test that image, imageData, imageBase64, image_data, image_base64 ARE filtered
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    // JSON with image data fields that SHOULD be filtered
    String jsonInput = '{"message": "test", "image": "base64data", "imageData": "moredata", "imageBase64": "encoded", "image_data": "underscored", "image_base64": "also_encoded", "normalField": "keep"}';
    JSONParser parser = JSON.createParser(jsonInput);
    parser.nextToken();

    JSONGenerator gen = JSON.createGenerator(false);

    // When
    Test.startTest();
    client.testBuildFilteredJson(parser, gen);
    Test.stopTest();

    // Then - These fields should be filtered
    String result = gen.getAsString();
    System.assert(
      !result.contains('"image"'),
      'image should be filtered: ' + result
    );
    System.assert(
      !result.contains('"imageData"'),
      'imageData should be filtered: ' + result
    );
    System.assert(
      !result.contains('"imageBase64"'),
      'imageBase64 should be filtered: ' + result
    );
    System.assert(
      !result.contains('"image_data"'),
      'image_data should be filtered: ' + result
    );
    System.assert(
      !result.contains('"image_base64"'),
      'image_base64 should be filtered: ' + result
    );
    // But normal fields should be kept
    System.assert(
      result.contains('"message"'),
      'message should be kept: ' + result
    );
    System.assert(
      result.contains('"normalField"'),
      'normalField should be kept: ' + result
    );
  }

  // ============================================================
  // PUT Method Body Handling Test
  // ============================================================

  @IsTest
  static void testInvoke_PUTWithBody() {
    // Given
    Map<String, String> credentials = new Map<String, String>{
      'token' => 'test_access_token'
    };
    TestHttpClient client = new TestHttpClient(
      credentials,
      'https://api.example.com'
    );

    Map<String, Object> requestBody = new Map<String, Object>{
      'name' => 'updated',
      'value' => 'new data'
    };

    MockHttpResponseWithRequestCapture mockResponse = new MockHttpResponseWithRequestCapture(
      200,
      '{"message": "updated", "code": 200}'
    );
    Test.setMock(HttpCalloutMock.class, mockResponse);

    // When
    Test.startTest();
    TestResponse response = (TestResponse) client.testInvoke(
      'PUT',
      'test/endpoint',
      null,
      null,
      requestBody,
      60000,
      TestResponse.class
    );
    Test.stopTest();

    // Then
    System.assertNotEquals(null, response, 'Response should not be null');
    System.assertEquals('updated', response.message, 'Message should match');

    // Verify the request body was sent
    String capturedBody = mockResponse.getCapturedRequestBody();
    System.assertNotEquals(
      null,
      capturedBody,
      'PUT request should have a body'
    );
    System.assert(
      capturedBody.contains('name'),
      'Body should contain name field'
    );
    System.assert(
      capturedBody.contains('value'),
      'Body should contain value field'
    );
  }
}

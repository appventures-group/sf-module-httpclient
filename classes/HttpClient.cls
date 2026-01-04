/**
 * @description Abstract HTTP client for making authenticated API calls
 *              Provides common functionality for HTTP operations including authentication,
 *              request building, response parsing, and error handling
 */
public abstract with sharing class HttpClient {
  // Maximum blob size for multipart uploads (4MB becomes ~5.3MB after base64 encoding, fits in 6MB sync heap)
  // For async contexts with 12MB heap, callers can override by catching the exception and handling larger files
  private static final Integer MAX_BLOB_SIZE_BYTES = 4000000;

  // Callout tracking for governor limit protection
  private static Integer calloutCount = 0;
  private static final Integer CALLOUT_WARNING_THRESHOLD = 80;

  // Reserved keywords that cannot be used as JSON field names
  private static final Set<String> RESERVED_KEYWORDS = new Set<String>{
    'abstract',
    'activate',
    'and',
    'any',
    'array',
    'as',
    'asc',
    'autonomous',
    'begin',
    'bigdecimal',
    'blob',
    'boolean',
    'break',
    'bulk',
    'by',
    'byte',
    'case',
    'cast',
    'catch',
    'char',
    'class',
    'collect',
    'commit',
    'const',
    'continue',
    'currency',
    'date',
    'datetime',
    'decimal',
    'default',
    'delete',
    'desc',
    'do',
    'double',
    'else',
    'end',
    'enum',
    'exception',
    'exit',
    'export',
    'extends',
    'false',
    'final',
    'finally',
    'float',
    'for',
    'from',
    'global',
    'goto',
    'group',
    'having',
    'hint',
    'if',
    'implements',
    'import',
    'in',
    'inner',
    'insert',
    'instanceof',
    'int',
    'integer',
    'interface',
    'into',
    'join',
    'like',
    'limit',
    'list',
    'long',
    'loop',
    'map',
    'merge',
    'new',
    'not',
    'null',
    'nulls',
    'number',
    'object',
    'of',
    'on',
    'or',
    'outer',
    'override',
    'package',
    'parallel',
    'pragma',
    'private',
    'protected',
    'public',
    'retrieve',
    'return',
    'rollback',
    'select',
    'set',
    'short',
    'sobject',
    'sort',
    'static',
    'string',
    'super',
    'switch',
    'synchronized',
    'system',
    'testmethod',
    'then',
    'this',
    'throw',
    'time',
    'transaction',
    'trigger',
    'true',
    'try',
    'undelete',
    'update',
    'upsert',
    'using',
    'virtual',
    'void',
    'webservice',
    'when',
    'where',
    'while'
  };

  /**
   * @description Sets authentication headers on the HTTP request
   *              Must be implemented by concrete subclasses to set appropriate auth headers
   * @param request The HttpRequest to set authentication on
   */
  protected abstract void setAuthentication(HttpRequest request);

  /**
   * @description Gets the base URL for the API
   *              Must be implemented by concrete subclasses
   * @return String containing the base API URL
   */
  protected abstract String getBaseUrl();

  /**
   * @description Customizes the HTTP request before sending
   *              Virtual method that can be overridden by subclasses to add custom headers or modifications
   * @param request The HttpRequest to customize
   * @return The customized HttpRequest
   */
  protected virtual HttpRequest customizeRequest(HttpRequest request) {
    return request;
  }

  /**
   * @description Gets a header value from response using case-insensitive matching
   * @param response The HTTP response
   * @param headerName The header name to search for (case-insensitive)
   * @return The header value or null if not found
   */
  private String getHeaderCaseInsensitive(
    HttpResponse response,
    String headerName
  ) {
    String lowerHeaderName = headerName.toLowerCase();
    for (String key : response.getHeaderKeys()) {
      if (key != null && key.toLowerCase().equals(lowerHeaderName)) {
        return response.getHeader(key);
      }
    }
    return null;
  }

  /**
   * @description Tracks callout usage and logs warning when approaching governor limit
   */
  private void trackCallout() {
    calloutCount++;
    if (calloutCount >= CALLOUT_WARNING_THRESHOLD) {
      Logger.warn(
        'Approaching callout limit: ' +
          calloutCount +
          '/100. Consider using bulk API patterns or Queueable chaining for high-volume operations.',
        'HttpClient'
      );
    }
  }

  /**
   * @description Validates a path parameter value for security
   *              Prevents directory traversal attacks by rejecting dangerous patterns
   * @param key The parameter name (for error messaging)
   * @param value The parameter value to validate
   * @throws IllegalArgumentException if the value contains dangerous patterns
   */
  private void validatePathParameter(String key, String value) {
    if (value == null) {
      throw new IllegalArgumentException(
        'Path parameter ' + key + ' cannot be null'
      );
    }
    if (value.contains('..') || value.contains('//') || value.startsWith('/')) {
      throw new IllegalArgumentException(
        'Path parameter ' + key + ' contains invalid characters'
      );
    }
  }

  /**
   * @description Sanitizes response body for logging to prevent information disclosure
   *              Redacts sensitive patterns like passwords, tokens, API keys
   * @param body The response body to sanitize
   * @return Sanitized body safe for logging
   */
  private String sanitizeForLogging(String body) {
    if (String.isBlank(body)) {
      return body;
    }
    // Truncate very long responses
    if (body.length() > 2000) {
      body = body.substring(0, 2000) + '... [truncated]';
    }
    // Redact sensitive patterns (case-insensitive)
    // Covers: password, token, apiKey, api_key, secret, client_secret,
    // private_key, access_token, refresh_token, authorization, bearer, credential
    body = body.replaceAll(
      '(?i)"(password|token|api_?key|secret|client_secret|private_key|' +
        'access_token|refresh_token|authorization|bearer|credential[s]?)"' +
        '\\s*:\\s*"[^"]*"',
      '"$1": "***REDACTED***"'
    );
    return body;
  }

  /**
   * @description Parses JSONL (JSON Lines) response into a list of objects
   * @param jsonlResponse The JSONL response string
   * @param responseType The type to deserialize each line to
   * @return List of deserialized objects
   */
  private List<Object> parseJsonlResponse(
    String jsonlResponse,
    Type responseType
  ) {
    List<Object> results = new List<Object>();
    if (String.isBlank(jsonlResponse)) {
      return results;
    }

    String[] lines = jsonlResponse.split('\n');
    for (String line : lines) {
      if (String.isNotBlank(line)) {
        // Use existing filtering method for each line
        Object parsed = parseJsonWithFiltering(line, responseType);
        if (parsed != null) {
          results.add(parsed);
        }
      }
    }
    return results;
  }

  /**
   * @description Invokes an HTTP request with multipart/form-data content type
   *
   * Supports text fields (String) and binary file fields (Blob).
   * Blob fields are automatically base64-encoded with Content-Transfer-Encoding: base64.
   *
   * @param method HTTP method (GET, POST, PUT, DELETE, etc.)
   * @param pathTemplate Path template with {parameter} placeholders
   * @param pathParameters Map of path parameter replacements
   * @param queryParameters Map of query string parameters
   * @param formFields Map of form field names to values (String or Blob)
   * @param timeOutInMs Request timeout in milliseconds
   * @param responseType Apex Type for deserializing JSON response
   * @return Deserialized response object of specified type
   * @throws CalloutException if request fails
   *
   * @example Blob upload
   * Map<String, Object> formFields = new Map<String, Object>{
   *     'bucketName' => 'my-bucket',
   *     'objectPath' => 'files/document.pdf',
   *     'file' => blobData
   * };
   * UploadResponse response = (UploadResponse) multipartInvoke(
   *     'POST', 'storage/uploadFile', null, null, formFields, 30000, UploadResponse.class
   * );
   */
  protected Object multipartInvoke(
    String method,
    String pathTemplate,
    Map<String, String> pathParameters,
    Map<String, String> queryParameters,
    Map<String, Object> formFields,
    Integer timeOutInMs,
    Type responseType
  ) {
    // Build endpoint URL
    String endpoint = getBaseUrl() + '/' + pathTemplate;

    // Handle path parameter substitution
    if (pathParameters != null) {
      for (String key : pathParameters.keySet()) {
        String value = pathParameters.get(key);
        // Validate path parameter to prevent directory traversal attacks
        validatePathParameter(key, value);
        // {+key} = expanded form, no encoding (allows slashes in path)
        endpoint = endpoint.replace('{+' + key + '}', value);
        // {key} = normal form, URL encode to handle special characters
        endpoint = endpoint.replace(
          '{' + key + '}',
          EncodingUtil.urlEncode(value, 'UTF-8')
        );
      }
    }

    // Add query parameters
    if (queryParameters != null && !queryParameters.isEmpty()) {
      List<String> params = new List<String>();
      for (String key : queryParameters.keySet()) {
        String value = queryParameters.get(key);
        params.add(
          EncodingUtil.urlEncode(key, 'UTF-8') +
            '=' +
            EncodingUtil.urlEncode(value, 'UTF-8')
        );
      }
      endpoint += '?' + String.join(params, '&');
    }

    // Generate boundary for multipart form data
    String boundary =
      '----WebKitFormBoundary' +
      EncodingUtil.base64Encode(Crypto.generateAesKey(128)).substring(0, 16);

    // Build multipart body using List to avoid repeated string concatenation (heap efficient)
    List<String> bodyParts = new List<String>();

    if (formFields != null) {
      // Create list of field names to avoid modifying Map while iterating
      List<String> fieldNames = new List<String>(formFields.keySet());

      for (String fieldName : fieldNames) {
        Object fieldValue = formFields.get(fieldName);

        if (fieldValue == null) {
          continue; // Skip null fields
        }

        bodyParts.add('--' + boundary + '\r\n');

        // Handle Blob fields (binary file data)
        if (fieldValue instanceof Blob) {
          Blob blobData = (Blob) fieldValue;
          // Validate blob size to prevent heap limit issues
          if (blobData.size() > MAX_BLOB_SIZE_BYTES) {
            throw new CalloutException(
              'File size ' +
                blobData.size() +
                ' bytes exceeds maximum allowed size of ' +
                MAX_BLOB_SIZE_BYTES +
                ' bytes for synchronous uploads'
            );
          }
          String filename = fieldName; // Use field name as filename by default

          bodyParts.add(
            'Content-Disposition: form-data; name="' +
              fieldName +
              '"; filename="' +
              filename +
              '"\r\n'
          );
          bodyParts.add('Content-Type: application/octet-stream\r\n');
          bodyParts.add('Content-Transfer-Encoding: base64\r\n\r\n');
          // Encode Blob to base64 and immediately remove Blob from Map to allow GC
          bodyParts.add(EncodingUtil.base64Encode(blobData));
          bodyParts.add('\r\n');
          // Remove Blob from Map to free memory before String.join()
          formFields.remove(fieldName);
        }
        // Handle String fields (text data)
        else {
          String stringValue = String.valueOf(fieldValue);
          bodyParts.add(
            'Content-Disposition: form-data; name="' + fieldName + '"\r\n\r\n'
          );
          bodyParts.add(stringValue + '\r\n');
        }
      }
    }

    // Close boundary
    bodyParts.add('--' + boundary + '--\r\n');

    // Join all parts once (single string allocation instead of repeated concatenation)
    String multipartBody = String.join(bodyParts, '');

    // Build HTTP request
    HttpRequest httpReq = new HttpRequest();
    httpReq.setEndpoint(endpoint);
    httpReq.setMethod(method);
    httpReq.setHeader(
      'Content-Type',
      'multipart/form-data; boundary=' + boundary
    );
    httpReq.setTimeout(timeOutInMs != null ? timeOutInMs : 120000);
    httpReq.setBody(multipartBody);

    // Set authentication
    setAuthentication(httpReq);

    // Allow subclasses to customize the request
    httpReq = customizeRequest(httpReq);

    if (Logger.shouldLog(LoggingLevel.FINE)) {
      String logMessage = '\n========== HTTP Multipart Request ==========\n';
      logMessage += 'Method: ' + method + '\n';
      logMessage += 'Endpoint: ' + endpoint + '\n';
      logMessage +=
        'Timeout: ' +
        (timeOutInMs != null ? timeOutInMs : 120000) +
        'ms\n';
      logMessage += 'Content-Type: multipart/form-data\n';
      logMessage +=
        '[Multipart body with ' +
        (formFields != null ? formFields.size() : 0) +
        ' fields]\n';
      logMessage += '===========================================';
      Logger.fine(logMessage, 'HttpClient.multipartInvoke');
    }

    // Track callout for governor limit protection
    trackCallout();

    // Execute HTTP call
    Http http = new Http();
    HttpResponse httpResp = http.send(httpReq);

    // Handle error response (4xx and 5xx status codes)
    if (httpResp.getStatusCode() >= 400) {
      handleErrorResponse(httpResp);
    }

    // Get response body
    String responseBody = httpResp.getBody();

    // Return void for operations that have no response body
    if (String.isBlank(responseBody)) {
      return null;
    }

    // Parse JSON response
    return parseJsonWithFiltering(responseBody, responseType);
  }

  /**
   * @description Centralized method for invoking HTTP API calls (backward-compatible overload)
   * @param method The HTTP method (GET, POST, PATCH, DELETE)
   * @param pathTemplate The API endpoint path template with placeholders
   * @param pathParameters Map of path parameters to be substituted in the endpoint
   * @param queryParameters Map of query parameters to be appended to the endpoint
   * @param requestBody The request body (if applicable) - Map/Object for JSON, String for raw body
   * @param timeOutInMs The timeout in milliseconds for the API call
   * @param responseType The expected response type for deserialization
   * @return The deserialized response object
   * @throws CalloutException when the API call fails
   */
  protected Object invoke(
    String method,
    String pathTemplate,
    Map<String, String> pathParameters,
    Map<String, String> queryParameters,
    Object requestBody,
    Integer timeOutInMs,
    Type responseType
  ) {
    return invoke(
      method,
      pathTemplate,
      pathParameters,
      queryParameters,
      requestBody,
      timeOutInMs,
      responseType,
      null
    );
  }

  /**
   * @description Centralized method for invoking HTTP API calls with custom headers
   * @param method The HTTP method (GET, POST, PATCH, DELETE)
   * @param pathTemplate The API endpoint path template with placeholders
   * @param pathParameters Map of path parameters to be substituted in the endpoint
   * @param queryParameters Map of query parameters to be appended to the endpoint
   * @param requestBody The request body (if applicable) - Map/Object for JSON, String for raw body
   * @param timeOutInMs The timeout in milliseconds for the API call
   * @param responseType The expected response type for deserialization
   * @param customHeaders Optional custom headers to add to the request
   * @return The deserialized response object
   * @throws CalloutException when the API call fails
   */
  protected Object invoke(
    String method,
    String pathTemplate,
    Map<String, String> pathParameters,
    Map<String, String> queryParameters,
    Object requestBody,
    Integer timeOutInMs,
    Type responseType,
    Map<String, String> customHeaders
  ) {
    // Build endpoint URL
    String endpoint = getBaseUrl() + '/' + pathTemplate;

    // Handle path parameter substitution
    if (pathParameters != null) {
      for (String key : pathParameters.keySet()) {
        String value = pathParameters.get(key);
        // Validate path parameter to prevent directory traversal attacks
        validatePathParameter(key, value);
        // {+key} = expanded form, no encoding (allows slashes in path)
        endpoint = endpoint.replace('{+' + key + '}', value);
        // {key} = normal form, URL encode to handle special characters
        endpoint = endpoint.replace(
          '{' + key + '}',
          EncodingUtil.urlEncode(value, 'UTF-8')
        );
      }
    }

    // Add query parameters
    if (queryParameters != null && !queryParameters.isEmpty()) {
      List<String> params = new List<String>();
      for (String key : queryParameters.keySet()) {
        String value = queryParameters.get(key);
        params.add(
          EncodingUtil.urlEncode(key, 'UTF-8') +
            '=' +
            EncodingUtil.urlEncode(value, 'UTF-8')
        );
      }
      endpoint += '?' + String.join(params, '&');
    }

    // Build HTTP request
    HttpRequest httpReq = new HttpRequest();
    httpReq.setEndpoint(endpoint);
    httpReq.setMethod(method);

    // Set standard headers
    httpReq.setHeader('Content-Type', 'application/json');
    httpReq.setHeader('Accept', 'application/json');

    // Set authentication using new pattern
    setAuthentication(httpReq);

    // Add custom headers if provided
    if (customHeaders != null && !customHeaders.isEmpty()) {
      for (String headerName : customHeaders.keySet()) {
        httpReq.setHeader(headerName, customHeaders.get(headerName));
      }
    }

    // Allow subclasses to customize the request
    httpReq = customizeRequest(httpReq);

    httpReq.setTimeout(timeOutInMs != null ? timeOutInMs : 120000); // Default 120 seconds

    // Add request body for POST/PUT/PATCH methods
    String jsonBody = null;
    Boolean isBlobBody = false;
    Boolean isStringBody = false;
    if (method == 'POST' || method == 'PUT' || method == 'PATCH') {
      if (requestBody != null) {
        // Handle Blob bodies separately (e.g., file uploads to GCS)
        if (requestBody instanceof Blob) {
          Blob blobBody = (Blob) requestBody;
          httpReq.setBodyAsBlob(blobBody);
          httpReq.setHeader('Content-Length', String.valueOf(blobBody.size()));
          isBlobBody = true;
        }
        // Handle String bodies directly (e.g., base64-encoded files) - NO JSON serialization
        else if (requestBody instanceof String) {
          String stringBody = (String) requestBody;
          httpReq.setBody(stringBody);
          isStringBody = true;
        } else {
          // JSON serialize Map/Object bodies
          jsonBody = JSON.serialize(requestBody);
          // Transform reserved keywords in outbound request (e.g., end_x -> end)
          jsonBody = sanitizeRequestBody(jsonBody);
          httpReq.setBody(jsonBody);
        }
      } else {
        // POST/PUT/PATCH with null body - set Content-Length: 0
        httpReq.setHeader('Content-Length', '0');
      }
    }

    if (Logger.shouldLog(LoggingLevel.FINE)) {
      // Log detailed request information
      String logMessage = '\n========== HTTP API Request ==========\n';
      logMessage += 'Method: ' + method + '\n';
      logMessage += 'Endpoint: ' + endpoint + '\n';
      logMessage +=
        'Timeout: ' +
        (timeOutInMs != null ? timeOutInMs : 120000) +
        'ms\n';

      // Log headers (excluding sensitive auth information)
      logMessage += '\n----- Request Headers -----\n';
      // Note: HttpRequest doesn't have getHeaderKeys(), so we log standard headers
      logMessage += 'Content-Type: application/json\n';
      logMessage += 'Accept: application/json\n';
      // Auth headers are set by setAuthentication - log as redacted
      logMessage += '[Authentication headers: REDACTED]\n';
      // Additional headers from customizeRequest - log as present
      logMessage += '[Custom headers may be present]\n';

      // Log request body
      logMessage += '\n----- Request Body -----\n';
      if (isBlobBody) {
        logMessage += '[Blob data - size logged in Content-Length header]\n';
      } else if (isStringBody) {
        String stringBody = (String) requestBody;
        // Log length only for large string bodies (e.g., base64 data)
        if (stringBody.length() > 1000) {
          logMessage +=
            '[String data - ' +
            stringBody.length() +
            ' characters]\n';
        } else {
          logMessage += stringBody + '\n';
        }
      } else if (String.isNotBlank(jsonBody)) {
        // Try to pretty print JSON if possible
        try {
          Object jsonObj = JSON.deserializeUntyped(jsonBody);
          logMessage += JSON.serializePretty(jsonObj) + '\n';
        } catch (Exception e) {
          // If not JSON, log as-is
          logMessage += jsonBody + '\n';
        }
      } else {
        logMessage += '[No Request Body]\n';
      }
      logMessage += '=======================================';

      Logger.fine(logMessage, 'HttpClient.invoke');
    }

    // Track callout for governor limit protection
    trackCallout();

    // Execute HTTP call
    Http http = new Http();
    HttpResponse httpResp = http.send(httpReq);

    // Handle error response
    if (httpResp.getStatusCode() >= 400) {
      handleErrorResponse(httpResp);
    }

    // Get response body
    String responseBody = httpResp.getBody();

    // Check for JSONL response type (case-insensitive)
    String contentType = getHeaderCaseInsensitive(httpResp, 'Content-Type');
    Boolean isJsonlResponse =
      contentType != null &&
      (contentType.contains('jsonl') || contentType.contains('x-jsonlines'));

    // Handle non-2xx status codes separately
    // Accept all 2xx status codes as success (200-299)
    Integer statusCode = httpResp.getStatusCode();
    if (statusCode < 200 || statusCode >= 300) {
      // Return the response body as a string for non-2xx status codes
      return responseBody;
    }

    // Return void for operations that have no response body
    if (String.isBlank(responseBody)) {
      return null;
    }

    // Parse the response body based on the content type
    if (isJsonlResponse) {
      // Parse as JSONL
      return parseJsonlResponse(responseBody, responseType);
    } else {
      // Use streaming parser to handle large responses efficiently
      // This also filters out image fields and replaces reserved keywords
      return parseJsonWithFiltering(responseBody, responseType);
    }
  }

  /**
   * @description Centralized method for invoking HTTP API calls that return binary content
   *              Similar to invoke() but returns Blob instead of parsing JSON
   * @param method The HTTP method (GET, POST, etc.)
   * @param pathTemplate The API endpoint path template with placeholders
   * @param pathParameters Map of path parameters to be substituted in the endpoint
   * @param queryParameters Map of query parameters to be appended to the endpoint
   * @param requestBody The request body (if applicable)
   * @param timeOutInMs The timeout in milliseconds for the API call
   * @return The response body as a Blob
   * @throws CalloutException when the API call fails
   */
  protected Blob invokeForBlob(
    String method,
    String pathTemplate,
    Map<String, String> pathParameters,
    Map<String, String> queryParameters,
    Object requestBody,
    Integer timeOutInMs
  ) {
    // Build endpoint URL
    String endpoint = getBaseUrl() + '/' + pathTemplate;

    // Handle path parameter substitution
    if (pathParameters != null) {
      for (String key : pathParameters.keySet()) {
        String value = pathParameters.get(key);
        // Validate path parameter to prevent directory traversal attacks
        validatePathParameter(key, value);
        // {+key} = expanded form, no encoding (allows slashes in path)
        endpoint = endpoint.replace('{+' + key + '}', value);
        // {key} = normal form, URL encode to handle special characters
        endpoint = endpoint.replace(
          '{' + key + '}',
          EncodingUtil.urlEncode(value, 'UTF-8')
        );
      }
    }

    // Add query parameters
    if (queryParameters != null && !queryParameters.isEmpty()) {
      List<String> params = new List<String>();
      for (String key : queryParameters.keySet()) {
        String value = queryParameters.get(key);
        params.add(
          EncodingUtil.urlEncode(key, 'UTF-8') +
            '=' +
            EncodingUtil.urlEncode(value, 'UTF-8')
        );
      }
      endpoint += '?' + String.join(params, '&');
    }

    // Build HTTP request
    HttpRequest httpReq = new HttpRequest();
    httpReq.setEndpoint(endpoint);
    httpReq.setMethod(method);
    httpReq.setTimeout(timeOutInMs != null ? timeOutInMs : 120000); // Default 120 seconds

    // Set authentication using pattern from parent class
    setAuthentication(httpReq);

    // Allow subclasses to customize the request
    httpReq = customizeRequest(httpReq);

    // Add request body if present
    if (
      requestBody != null &&
      (method == 'POST' ||
      method == 'PATCH' ||
      method == 'PUT')
    ) {
      if (requestBody instanceof Blob) {
        Blob blobBody = (Blob) requestBody;
        httpReq.setBodyAsBlob(blobBody);
        httpReq.setHeader('Content-Length', String.valueOf(blobBody.size()));
      } else if (requestBody instanceof String) {
        httpReq.setBody((String) requestBody);
      } else {
        // JSON serialize for objects/maps
        String jsonBody = JSON.serialize(requestBody);
        jsonBody = sanitizeRequestBody(jsonBody);
        httpReq.setBody(jsonBody);
        httpReq.setHeader('Content-Type', 'application/json');
      }
    }

    if (Logger.shouldLog(LoggingLevel.FINE)) {
      String logMessage = '\n========== HTTP Binary Request ==========\n';
      logMessage += 'Method: ' + method + '\n';
      logMessage += 'Endpoint: ' + endpoint + '\n';
      logMessage +=
        'Timeout: ' +
        (timeOutInMs != null ? timeOutInMs : 120000) +
        'ms\n';
      logMessage += 'Expected Response: Binary (Blob)\n';
      logMessage += '========================================';
      Logger.fine(logMessage, 'HttpClient.invokeForBlob');
    }

    // Track callout for governor limit protection
    trackCallout();

    // Execute HTTP call
    Http http = new Http();
    HttpResponse httpResp = http.send(httpReq);

    // Handle error response
    if (httpResp.getStatusCode() >= 400) {
      handleErrorResponse(httpResp);
    }

    // Check for success status codes (2xx)
    Integer statusCode = httpResp.getStatusCode();
    if (statusCode < 200 || statusCode >= 300) {
      throw new CalloutException(
        'Received non-success status code ' +
          statusCode +
          '. Expected 2xx for binary download.'
      );
    }

    // Return response as Blob
    return httpResp.getBodyAsBlob();
  }

  /**
   * @description Parses JSON response using streaming parser to avoid heap issues
   *              Replaces reserved keywords and filters out image fields
   * @param jsonResponse The raw JSON response string
   * @param responseType The expected response type for deserialization
   * @return Parsed and filtered object
   */
  protected virtual Object parseJsonWithFiltering(
    String jsonResponse,
    Type responseType
  ) {
    if (String.isBlank(jsonResponse)) {
      return null;
    }

    // If caller wants raw string response, return it without parsing
    if (responseType == String.class) {
      return jsonResponse;
    }

    // Use JSONParser to read and JSONGenerator to write filtered JSON
    JSONParser parser = JSON.createParser(jsonResponse);
    parser.nextToken(); // Move to first token

    // Create generator to build filtered JSON
    JSONGenerator gen = JSON.createGenerator(false);

    // Build the filtered JSON
    buildFilteredJson(parser, gen);

    // Get the filtered JSON string
    String filteredJson = gen.getAsString();

    // Deserialize to the requested type
    try {
      return JSON.deserialize(filteredJson, responseType);
    } catch (Exception ex) {
      Logger.exception(ex);
      throw ex;
    }
  }

  /**
   * @description Transforms reserved keywords in outbound JSON by removing _x suffix
   *              Converts field_x back to field for API compatibility
   * @param jsonString The JSON string with _x suffixed reserved keywords
   * @return JSON string with _x suffixes removed from reserved keywords
   */
  protected String sanitizeRequestBody(String jsonString) {
    if (String.isBlank(jsonString)) {
      return jsonString;
    }

    // Use JSONParser to read and JSONGenerator to write transformed JSON
    JSONParser parser = JSON.createParser(jsonString);
    parser.nextToken(); // Move to first token

    // Create generator to build transformed JSON
    JSONGenerator gen = JSON.createGenerator(false);

    // Build the transformed JSON with outbound keyword transformation and null removal
    buildTransformedJson(parser, gen, true);

    // Get the transformed JSON string
    return gen.getAsString();
  }

  /**
   * @description Builds transformed JSON with keyword transformation
   * @param parser The JSON parser to read from
   * @param gen The JSON generator to write to
   * @param isOutbound True to remove _x suffix, false to add _x suffix
   */
  private void buildTransformedJson(
    JSONParser parser,
    JSONGenerator gen,
    Boolean isOutbound
  ) {
    JSONToken token = parser.getCurrentToken();
    String currentFieldName = null;

    while (token != null) {
      if (token == JSONToken.FIELD_NAME) {
        String fieldName = parser.getText();

        if (isOutbound) {
          // Remove _x suffix from reserved keywords for outbound requests
          if (fieldName.endsWith('_x') && fieldName.length() > 2) {
            String baseFieldName = fieldName.substring(
              0,
              fieldName.length() - 2
            );
            if (RESERVED_KEYWORDS.contains(baseFieldName.toLowerCase())) {
              fieldName = baseFieldName;
            }
          }
        } else {
          // Skip image data fields to save heap space - only filter fields likely to contain base64 image data
          String lowerFieldName = fieldName.toLowerCase();
          if (
            lowerFieldName.equals('image') ||
            lowerFieldName.equals('imagedata') ||
            lowerFieldName.equals('imagebase64') ||
            lowerFieldName.equals('image_data') ||
            lowerFieldName.equals('image_base64')
          ) {
            parser.nextToken(); // move to value
            parser.skipChildren(); // skip the entire image value
            token = parser.nextToken(); // get next token after skipping
            continue;
          }

          // Add _x suffix to reserved keywords for inbound responses
          if (RESERVED_KEYWORDS.contains(lowerFieldName)) {
            fieldName = fieldName + '_x';
          }
        }

        // Store the field name temporarily
        currentFieldName = fieldName;
        token = parser.nextToken();

        // Check if the next token is null and skip both field name and value
        if (token == JSONToken.VALUE_NULL) {
          currentFieldName = null;
          token = parser.nextToken();
          continue;
        }

        // Write the field name only if we're keeping the value
        gen.writeFieldName(currentFieldName);
        currentFieldName = null;
        continue;
      } else if (token == JSONToken.START_OBJECT) {
        gen.writeStartObject();
      } else if (token == JSONToken.END_OBJECT) {
        gen.writeEndObject();
      } else if (token == JSONToken.START_ARRAY) {
        gen.writeStartArray();
      } else if (token == JSONToken.END_ARRAY) {
        gen.writeEndArray();
      } else if (token == JSONToken.VALUE_STRING) {
        gen.writeString(parser.getText());
      } else if (token == JSONToken.VALUE_NUMBER_INT) {
        gen.writeNumber(parser.getIntegerValue());
      } else if (token == JSONToken.VALUE_NUMBER_FLOAT) {
        gen.writeNumber(parser.getDecimalValue());
      } else if (token == JSONToken.VALUE_TRUE) {
        gen.writeBoolean(true);
      } else if (token == JSONToken.VALUE_FALSE) {
        gen.writeBoolean(false);
      } else if (token == JSONToken.VALUE_NULL) {
        gen.writeNull();
      }

      token = parser.nextToken();
    }
  }

  /**
   * @description Builds filtered JSON, skipping image fields and replacing reserved keywords
   * @param parser The JSON parser to read from
   * @param gen The JSON generator to write to
   */
  protected void buildFilteredJson(JSONParser parser, JSONGenerator gen) {
    // Use the shared helper method for inbound transformation (adds _x suffix and filters images)
    buildTransformedJson(parser, gen, false);
  }

  /**
   * @description Handles error responses from the API
   * @param response The HTTP response to check
   */
  protected virtual void handleErrorResponse(HttpResponse response) {
    Integer statusCode = response.getStatusCode();
    String responseBody = response.getBody();
    String errorMessage = 'API Error: ' + statusCode;

    // Log detailed error response information
    String logMessage = '\n========== HTTP API Error Response ==========\n';
    logMessage += 'Status Code: ' + statusCode + '\n';
    logMessage += 'Status: ' + response.getStatus() + '\n';

    // Log headers
    logMessage += '\n----- Response Headers -----\n';
    for (String headerKey : response.getHeaderKeys()) {
      String headerValue = response.getHeader(headerKey);
      if (headerValue != null) {
        logMessage += headerKey + ': ' + headerValue + '\n';
      }
    }

    // Log response body (sanitized to prevent information disclosure)
    logMessage += '\n----- Response Body (Sanitized) -----\n';
    if (String.isNotBlank(responseBody)) {
      // Sanitize response body before logging to redact sensitive data
      String sanitizedBody = sanitizeForLogging(responseBody);
      // Try to pretty print JSON if possible
      try {
        Object jsonObj = JSON.deserializeUntyped(sanitizedBody);
        logMessage += JSON.serializePretty(jsonObj) + '\n';
      } catch (Exception e) {
        // If not JSON, log as-is
        logMessage += sanitizedBody + '\n';
      }
    } else {
      logMessage += '[Empty Response Body]\n';
    }
    logMessage += '==============================================';

    // Log the complete error details
    Logger.error(logMessage, 'HttpClient.handleErrorResponse');

    // Parse error message from response body
    try {
      if (String.isNotBlank(responseBody)) {
        Map<String, Object> errorResponse = (Map<String, Object>) JSON.deserializeUntyped(
          responseBody
        );
        if (errorResponse.containsKey('error')) {
          Object errorValue = errorResponse.get('error');

          // Handle error as string (e.g., Google Cloud Functions: "error": "Forbidden")
          if (errorValue instanceof String) {
            errorMessage += ' - ' + (String) errorValue;
          }
          // Handle error as object with message/details
          else if (errorValue instanceof Map<String, Object>) {
            Map<String, Object> error = (Map<String, Object>) errorValue;
            if (error.containsKey('message')) {
              errorMessage += ' - ' + error.get('message');
            }
            // Also check for additional error details
            if (error.containsKey('details')) {
              List<Object> details = (List<Object>) error.get('details');
              if (!details.isEmpty()) {
                errorMessage += ' | Details: ' + JSON.serialize(details);
              }
            }
          }
        }
      }
    } catch (Exception e) {
      // If we can't parse error response, use default message
      Logger.debug(
        'Could not parse error response: ' + e.getMessage(),
        'HttpClient.handleErrorResponse'
      );
    }

    // Build full error message based on status code
    String fullErrorMessage;
    if (statusCode == 400) {
      fullErrorMessage = System.Label.HTTP_ClientError + ' ' + errorMessage;
    } else if (statusCode == 401) {
      fullErrorMessage = System.Label.HTTP_AuthenticationFailed + ' ' + errorMessage;
    } else if (statusCode == 403) {
      fullErrorMessage = System.Label.HTTP_AuthorizationFailed + ' ' + errorMessage;
    } else if (statusCode == 404) {
      fullErrorMessage = System.Label.HTTP_ResourceNotFound + ' ' + errorMessage;
    } else if (statusCode == 429) {
      fullErrorMessage = System.Label.HTTP_RateLimitExceeded + ' ' + errorMessage;
    } else if (statusCode >= 500) {
      fullErrorMessage = System.Label.HTTP_ServerError + ' ' + errorMessage;
    } else {
      fullErrorMessage = errorMessage;
    }

    // Throw HttpClientException with status code and response body for programmatic handling
    throw new HttpClientException(fullErrorMessage, statusCode, responseBody);
  }
}

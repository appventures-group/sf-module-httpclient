/**
 * Created by jaapbranderhorst on 19/09/2025.
 */

public with sharing class HttpClientException extends Exception {
    public Integer errorCode { get; private set; }
    public String responseBody { get; private set; }

    public HttpClientException(String status, Integer errorCode, String responseBody) {
        this('HTTP ' + errorCode + ' - ' + status);
        this.errorCode = errorCode;
        this.responseBody = responseBody;
    }
}
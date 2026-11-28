<?php

use Illuminate\Support\Facades\Route;

// The resume page. The browser fetches the profile from the API service.
// API_URL and the Application Insights connection string are set on the container
// by Terraform (the connection string comes from Key Vault via Managed Identity).
Route::get('/', function () {
    return view('resume', [
        'apiUrl' => rtrim(env('API_URL', 'http://localhost:8001'), '/'),
        'aiConnectionString' => env('APPLICATIONINSIGHTS_CONNECTION_STRING'),
    ]);
});

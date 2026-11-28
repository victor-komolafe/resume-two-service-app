<?php

use Illuminate\Support\Facades\Route;

// Every route here is prefixed with /api and is stateless (no session, no cookies).
// CORS for api/* is allowed by Laravel's default config, so the web front end
// (on a different domain) can call it from the browser.

Route::get('/profile', function () {
    return response()->json([
        'name' => 'Victor Komolafe',
        'title' => 'Backend & Mobile Developer',
        'summary' => 'Backend and mobile (Flutter) developer who enjoys building reliable APIs and the apps that use them, now focused on cloud and DevOps.',
        'education' => [
            ['degree' => 'MSc (in progress)', 'school' => 'Nigerian University of Technology and Management (NUTM)'],
            ['degree' => 'BSc Computer Science', 'school' => 'University of Ilorin'],
        ],
        'skills' => [
            'PHP / Laravel', 'Flutter & Dart', 'Backend APIs', 'Node.js / NestJS', 'Java',
            'Docker', 'Azure', 'Terraform', 'GitHub Actions', 'OIDC / SSO',
        ],
        'projects' => [
            ['name' => 'Two-service resume app', 'detail' => 'This site: a Laravel web front end and a Laravel API in separate Docker containers on Azure Container Apps, built with Terraform and GitHub Actions.'],
            ['name' => 'Key Vault secrets demo', 'detail' => 'Web app reading its database credential from Azure Key Vault through a Managed Identity.'],
        ],
    ]);
});

// Deliberate failure, used to demonstrate monitoring.
Route::get('/fail', function () {
    abort(500, 'Simulated failure for alert testing');
});

<h1>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/logo-dark.svg">
    <img alt="Rokapi" src=".github/logo-light.svg" width="260">
  </picture>
</h1>

A tabletop adventure, told by an AI narrator. The narrator writes every scene
around your choices and your dice and plays it out to an ending you earned.
Play alone or with up to four friends, in English or Turkish, in the browser
or on iOS and Android.

https://github.com/user-attachments/assets/307dff53-a6e1-4659-af30-40017857e186



## Running in development

You need Ruby 4.0.10. The narrator needs an OpenAI key in the Rails
credentials as `openai.api_key`. Then:

```sh
bin/setup
```

This installs gems, prepares the database and starts the server at
http://localhost:3000. Next time, start it with `bin/dev`.

To sign in, enter any email address. In development no email is sent; the
sign-in code is written to `tmp/mails/`. `bin/rokapi` plays the game against
the running server one step at a time (`bin/rokapi help`).

The iOS and Android apps are Hotwire Native shells around the same screens;
see `native/README.md`.

## Running tests

```sh
bin/ci
```

This runs the style check, the security audits and the tests. The tests stub
the narrator, so no API key is needed and nothing is sent anywhere.

## Deploying

Rokapi deploys with Kamal. `config/deploy.yml` holds example values: replace
the server address and the host name with your own. Secrets are read by
`.kamal/secrets` from `config/master.key`, which is not in the repository:
delete `config/credentials.yml.enc` and run `bin/rails credentials:edit` to
make your own. Then:

```sh
bin/kamal deploy
```

## License

[PolyForm Noncommercial 1.0.0](LICENSE.md).

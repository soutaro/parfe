# Meter

A client that submits the values of a meter to a server over a socket. `examples/ledger` is about what an object keeps, and this example is about what a program does to the world outside it: the specification says what is sent to the server, how many times, and what the server has answered, which no object of Ruby keeps.

| File | Read by | What it has |
| --- | --- | --- |
| `extern/socket.parfe` | a reviewer and the checker | what the proofs trust of `TCPSocket`: the model `history`, the lines written and read, and what `write` and `gets` add to it |
| `spec/meter/protocol.parfe` | a reviewer and the checker | the lines of the protocol, `login` and `put`, and the histories `accepted` and `submitted` |
| `spec/meter/client.parfe` | a reviewer and the checker | the contracts of `Client` |
| `src/meter/client.parfeb` | the checker only | the bodies |
| `src/meter/server.parfeb`, `src/main.parfeb` | the checker only | a server for the example, which runs in a Ractor, and the program: nothing is proved of what the server does |

What the specification says:

- `submit(value)` returns with `socket->history′ = socket->history + accepted(put(value))`: the line of the value was sent once, nothing else was sent, and the server answered `OK` to it.
- `submit_all(values)` returns with the same of each value, in their order: `submitted(values, 0)`.
- `invariant accepted(login(token)) ⊑ socket->history`: the server has accepted the token before anything else is sent. `connect` logs in, and `new Client` takes a socket that has logged in only.
- `constraint socket->history ⊑ socket->history′`: what is sent is not taken back, also where a method raises.
- Where `submit` raises `Refused`, the value was sent, and the server answered something else.

What it does not say:

- The contracts of `extern/socket.parfe` are not proved. `parfe review` lists them, with the other methods that the bodies call.
- The history is of this side of the socket. That the server has the value where it answers `OK` is a promise of the server, which the proofs do not read.
- Where `submit` raises `IOError` or `SystemCallError`, the line, or a part of it, can have been sent, and the server can have the value: a program that submits it again can submit it twice.

```bash
bundle exec exe/parfe check examples/meter/parfe.yml
bundle exec exe/parfe review examples/meter/parfe.yml
bundle exec exe/parfe build examples/meter/parfe.yml
ruby examples/meter/build/loader.rb
```

## Changes of the bodies

Each row is one change of `client.parfeb`. `parfe check` rejects each of them, and "Rejected by" is the clause of the first error that it reports. `test/examples_test.rb` checks every row.

| Change | Rejected by |
| --- | --- |
| `submit` sends nothing | `raises Refused ensures socket->history + [Event(:sent, put(value))] ⊑ socket->history′`; the postcondition does not hold either |
| `submit` sends the value twice | `ensures socket->history′ = socket->history + accepted(put(value))` |
| `submit` sends another value | the same clause of `raises Refused`; the postcondition does not hold either |
| `submit` sends no newline | the same clause of `raises Refused`; the postcondition does not hold either |
| `submit` prints another line to the socket, by `IO#puts` | the invariant: `IO#puts` does not say what it does to `history`, which is not known after it |
| `submit` does not wait for the answer | `ensures socket->history′ = socket->history + accepted(put(value))` |
| `submit` ignores the answer | the same postcondition |
| `submit` returns where the server has closed the connection | the same postcondition |
| `submit` returns where the connection fails | the same postcondition |
| `submit` sends a refused value again | the same postcondition |
| `connect` does not log in | `requires accepted(login(token)) ⊑ connection->history` of `new Client` |
| `connect` ignores the answer | the same precondition |
| `submit_all` leaves out the first value | `ensures socket->history′ = socket->history + submitted(values->elements, 0)` |
| `submit_all` leaves out the last value | the postcondition of the private method that it calls, which says the same from an index on |
| `submit_all` submits the last value first | the same postcondition |

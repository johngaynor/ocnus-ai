This session is a fresh one. ocnus ended the session that was working on {card} in this tab and started this one in its place, with `ocnus task restart {space} {card}`, so that the card goes on with what its phase gives an agent now. That session's conversation is not here, but the card, its hand-offs and its task are: read the card with `ocnus linear read {card}` and its hand-offs with `ocnus task log {space} {card}` before you go on.

The card is under way, so don't start with the first skill named above: carry on from where it stopped, as its latest hand-off says. There, the `{step}` step ended `{status}`.

## done

Its `next` is `{next}`: go straight on to it, as `done` says above, without waiting for me.

## failed

It failed, saying: {reason}

Run the `{step}` step again{skill}, from its start: I restarted the session so that it can do what the last one could not, so this once `failed` is not where you stop. Then act on how the step ends, as above.

## needs-human

It asked me a question, which still waits on my answer. Go back into the `{step}` step{skill}, and ask me the same question again, with its options, as the step asks it, then wait for my answer. The hand-off that asked it is recorded already, so don't record it again. When I answer, record my answer and carry on with the step, as the skill describes.

Question: {question}

Options: {options}

## waiting

It was waiting for the pull request of the slice below to open, which ocnus's watch tells you of once it is open, or once the slice below has merged, with a message that starts `ocnus-merges:`: that is not my answer. Go back into the `{step}` step{skill}, and run it from the top, as the skill says: when the pull request below is open, go on; when it is still not open, record the wait again, as the skill shows, and end your turn, asking me nothing.

## answered

I had answered its question: {answer}

My answer is recorded already, so don't record it again. Go back into the `{step}` step{skill}, and carry on from my answer, as the skill describes.

When that answer is `Something else / dismiss`, I turned down every option, to tell you in this chat what I want instead, so don't carry on yet: ask nothing, record no other hand-off and run nothing, and wait for me to type here. What I type next is my answer: record it, as the skill describes, then carry on with the step. If I say "brief" or `/brief` in that wait, give the brief, record nothing, and wait again.

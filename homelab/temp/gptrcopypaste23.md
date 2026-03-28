Yep — the Samba `tdbsam` database **is case sensitive for usernames**.

---

### What that means:

1. If you created a user:

```bash
sudo smbpasswd -a TheHold
```

* The username is literally `TheHold`
* A client trying to authenticate as `thehold` will **fail**, even though it looks like the same name to you

2. Conversely, if you create all-lowercase:

```bash
sudo smbpasswd -a thehold
```

* The lowercase name is what Samba expects
* That matches your lowercase convention in the rest of your setup

---

### Practical tip for TheHold

Since everything in your current setup is lowercase:

* Stick with lowercase for Samba usernames (`thehold`, `pi`, etc.)
* Be consistent — especially if you’re mapping shares to Linux users, because Linux itself is also case sensitive

> TL;DR: Yes, `tdbsam` usernames are case sensitive, so `TheHold` ≠ `thehold`.

---

If you want, I can also show a quick trick to **list all users in `tdbsam` and confirm their exact casing**, so you don’t accidentally mix them up. Do you want me to do that?

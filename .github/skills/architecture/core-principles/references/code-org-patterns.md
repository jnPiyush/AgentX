# Separation of Concerns, DI & Module Organization

## Layers (canonical example)
Controller (HTTP only) -> Service (business rules) -> Repository (data access).
No SQL, connection strings, SMTP or secrets in controllers.

```csharp
// Core: interfaces and domain
public interface IUserRepository
{
    Task<User?> FindByEmailAsync(string email);
    Task<User> CreateAsync(User user);
}

// Core: business logic depends only on abstractions
public class UserService(IUserRepository users, IEmailService email, IPasswordHasher<User> hasher) : IUserService
{
    public async Task<User> RegisterUserAsync(RegisterDto data)
    {
        if (await users.FindByEmailAsync(data.Email) is not null)
            throw new DuplicateEmailException(data.Email);
        var user = new User { Email = data.Email, Name = data.Name };
        user.PasswordHash = hasher.HashPassword(user, data.Password);
        user = await users.CreateAsync(user);
        await email.SendWelcomeEmailAsync(user);
        return user;
    }
}

// Api: thin controller; map domain exceptions to status codes in middleware
[ApiController, Route("api/[controller]")]
public class UsersController(IUserService service) : ControllerBase
{
    [HttpPost("register")]
    public async Task<IActionResult> Register([FromBody] RegisterDto request)
    {
        var user = await service.RegisterUserAsync(request);
        return Created($"/api/users/{user.Id}", user.ToDto());
    }
}
```

## DI registration (Program.cs)

```csharp
builder.Services.AddDbContext<ApplicationDbContext>(o =>
    o.UseNpgsql(builder.Configuration.GetConnectionString("DefaultConnection")));
builder.Services.AddScoped<IUserRepository, UserRepository>();   // Infrastructure
builder.Services.AddScoped<IUserService, UserService>();         // Core
builder.Services.AddScoped<IEmailService, EmailService>();       // Infrastructure
```

## Feature folders inside each layer

```
src/MyApp.Api/Features/Users/UsersController.cs
src/MyApp.Core/Features/Users/{User.cs, UserDto.cs, IUserRepository.cs, UserService.cs}
src/MyApp.Infrastructure/Features/Users/UserRepository.cs
```

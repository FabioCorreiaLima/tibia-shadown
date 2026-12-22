/** Errors the services throw; the HTTP layer turns them into status codes. */
export class AppError extends Error {
  constructor(message: string, readonly statusCode = 400, readonly code = "BAD_REQUEST") {
    super(message);
    this.name = new.target.name;
  }
}

export class NotFoundError extends AppError {
  constructor(what: string) {
    super(`${what} not found`, 404, "NOT_FOUND");
  }
}

export class ConflictError extends AppError {
  constructor(message: string, code = "CONFLICT") {
    super(message, 409, code);
  }
}

export class UnauthorizedError extends AppError {
  constructor(message = "Invalid credentials") {
    super(message, 401, "UNAUTHORIZED");
  }
}

export class ForbiddenError extends AppError {
  constructor(message = "Not allowed") {
    super(message, 403, "FORBIDDEN");
  }
}

export const emailTaken = () => new ConflictError("This email already has an account", "EMAIL_TAKEN");
export const nameTaken = () => new ConflictError("This name is already taken", "NAME_TAKEN");
